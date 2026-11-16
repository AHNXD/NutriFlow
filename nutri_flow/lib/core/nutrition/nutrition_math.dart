/// Nutrition arithmetic, kept free of Flutter so it can be unit-tested.
///
/// Every constant here is a published value, not a tuned one — see the
/// citation on each. These numbers drive advice given to patients, so
/// nothing in this file should be changed without a source.
library;

enum Sex {
  male('ذكر'),
  female('أنثى');

  const Sex(this.labelAr);
  final String labelAr;
}

/// Activity multipliers applied to BMR to get TDEE.
///
/// The published ladder has **five** rungs, not four. A common mistake is
/// to label 1.9 as "very active" and stop there; 1.9 is the athlete /
/// physical-labour tier, and skipping 1.725 overstates the needs of an
/// ordinary person who trains most days — by roughly 175 kcal on a
/// 1000 kcal BMR.
enum ActivityLevel {
  sedentary(1.2, 'قليل الحركة', 'عمل مكتبي وبلا تمارين تقريبًا'),
  light(1.375, 'خفيف الحركة', 'تمارين خفيفة ١–٣ أيام في الأسبوع'),
  moderate(1.55, 'متوسط الحركة', 'تمارين متوسطة ٣–٥ أيام في الأسبوع'),
  veryActive(1.725, 'عالي الحركة', 'تمارين شاقة ٦–٧ أيام في الأسبوع'),
  extraActive(1.9, 'شديد الحركة', 'تمارين شاقة يوميًا أو عمل بدني شاق');

  const ActivityLevel(this.factor, this.labelAr, this.descriptionAr);

  final double factor;
  final String labelAr;
  final String descriptionAr;
}

/// WHO body-mass-index bands for adults.
enum BmiBand {
  underweight('نقص في الوزن'),
  normal('وزن طبيعي'),
  overweight('زيادة في الوزن'),
  obese1('سمنة من الدرجة الأولى'),
  obese2('سمنة من الدرجة الثانية'),
  obese3('سمنة مفرطة');

  const BmiBand(this.labelAr);
  final String labelAr;
}

class NutritionMath {
  NutritionMath._();

  /// BMI = kg / m². WHO/CDC standard.
  static double bmi({required double weightKg, required double heightCm}) {
    final metres = heightCm / 100;
    return weightKg / (metres * metres);
  }

  /// WHO adult cut-offs. The bands are open at the top of each range
  /// (25.0 is already "overweight", not the top of "normal").
  static BmiBand bmiBand(double bmi) {
    if (bmi < 18.5) return BmiBand.underweight;
    if (bmi < 25) return BmiBand.normal;
    if (bmi < 30) return BmiBand.overweight;
    if (bmi < 35) return BmiBand.obese1;
    if (bmi < 40) return BmiBand.obese2;
    return BmiBand.obese3;
  }

  /// Basal metabolic rate, Mifflin-St Jeor (1990) — the equation clinical
  /// guidelines prefer over Harris-Benedict for its smaller error.
  ///
  ///   BMR = 10·kg + 6.25·cm − 5·age + s
  ///   s = +5 for men, −161 for women
  ///
  /// The sex term is the *only* difference between the two forms; the
  /// 166 kcal gap it creates is the whole reason sex is asked for.
  static double bmr({
    required Sex sex,
    required double weightKg,
    required double heightCm,
    required int ageYears,
  }) {
    final base = (10 * weightKg) + (6.25 * heightCm) - (5 * ageYears);
    return base + (sex == Sex.male ? 5 : -161);
  }

  /// Total daily energy expenditure = BMR × activity factor.
  static double tdee({required double bmr, required ActivityLevel activity}) =>
      bmr * activity.factor;

  /// Grams of a macronutrient for [percent] of [calories].
  ///
  /// Atwater factors: protein and carbohydrate yield 4 kcal/g, fat 9 kcal/g.
  /// [percent] is 0–100, not a fraction.
  static double macroGrams({
    required double calories,
    required double percent,
    required double kcalPerGram,
  }) => (calories * (percent / 100)) / kcalPerGram;

  static const proteinKcalPerGram = 4.0;
  static const carbKcalPerGram = 4.0;
  static const fatKcalPerGram = 9.0;

  /// Energy in a kilogram of body fat, the classic 7700 kcal figure (the
  /// 3500 kcal-per-pound rule in metric).
  ///
  /// A planning rule of thumb, not a promise: real weight change diverges
  /// as metabolism adapts, so the projection it feeds is deliberately
  /// labelled as an estimate.
  static const kcalPerKgBodyFat = 7700.0;

  /// Projected weekly weight change for a daily surplus/deficit, in kg.
  /// Negative [dailyDelta] gives negative (losing) weight.
  static double weeklyWeightChangeKg(double dailyDelta) =>
      (dailyDelta * 7) / kcalPerKgBodyFat;
}

/// Preset adjustments to maintenance calories.
///
/// 500 kcal/day is the standard clinical increment — it works out to about
/// half a kilo a week, which is the rate guidelines describe as safe.
enum CalorieGoal {
  loseFast(-500, 'نزول أسرع'),
  loseSlow(-250, 'نزول تدريجي'),
  maintain(0, 'ثبات'),
  gainSlow(250, 'زيادة تدريجية'),
  gainFast(500, 'زيادة أسرع');

  const CalorieGoal(this.delta, this.labelAr);

  /// kcal/day added to TDEE.
  final int delta;
  final String labelAr;
}

/// One macro split and the grams it works out to at a given calorie target.
class MacroSplit {
  const MacroSplit({
    required this.proteinPercent,
    required this.carbPercent,
    required this.fatPercent,
  });

  final double proteinPercent;
  final double carbPercent;
  final double fatPercent;

  double get total => proteinPercent + carbPercent + fatPercent;

  /// Percentages that don't add to 100 silently mis-state the plan, so the
  /// UI blocks on this rather than rounding it away.
  bool get isValid => (total - 100).abs() < 0.01;

  double proteinGrams(double calories) => NutritionMath.macroGrams(
    calories: calories,
    percent: proteinPercent,
    kcalPerGram: NutritionMath.proteinKcalPerGram,
  );

  double carbGrams(double calories) => NutritionMath.macroGrams(
    calories: calories,
    percent: carbPercent,
    kcalPerGram: NutritionMath.carbKcalPerGram,
  );

  double fatGrams(double calories) => NutritionMath.macroGrams(
    calories: calories,
    percent: fatPercent,
    kcalPerGram: NutritionMath.fatKcalPerGram,
  );
}
