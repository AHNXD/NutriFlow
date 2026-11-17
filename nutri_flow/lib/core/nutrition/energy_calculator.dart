/// Energy equations beyond Mifflin-St Jeor, so a plan can be written with
/// either the American or the British clinical convention.
///
/// Every constant here is a published value, not a tuned one — the citation
/// sits above each table. These numbers drive advice given to patients, so
/// nothing in this file should be changed without a source.
library;

import 'package:nutri_flow/core/nutrition/calc_step.dart';
import 'package:nutri_flow/core/nutrition/nutrition_math.dart';

/// Which published convention the numbers follow.
///
/// The two conventions differ in two *independent* places, not one: the
/// equation that predicts resting energy, and the grams of carbohydrate
/// one counted portion stands for. [carbPortionGrams] carries the second.
enum CalcMethod {
  /// Mifflin-St Jeor for adults, IOM/DRI EER for ages 3–18.
  american('أمريكية', 'Mifflin-St Jeor · IOM EER', 15),

  /// Henry (Oxford) at every age — the equations SACN adopted for the UK
  /// in its 2011 energy report, and which the BDA manual describes as the
  /// most rigorously tested of the common BMR equations.
  british('بريطانية', 'Henry (Oxford) · SACN', 10);

  const CalcMethod(this.labelAr, this.sourceAr, this.carbPortionGrams);

  final String labelAr;
  final String sourceAr;

  /// Grams of carbohydrate in one counted portion. 15 g is the US exchange
  /// / "carb choice"; the UK counts in 10 g portions (CP), the unit DAFNE
  /// and Diabetes UK teach.
  ///
  /// This is a *counting* unit only. The UK portion system defines no
  /// protein or fat per portion, so the exchange solve itself stays on the
  /// American lists under either method — see `exchange_math.dart`.
  final int carbPortionGrams;

  CalcMethod get other =>
      this == CalcMethod.american ? CalcMethod.british : CalcMethod.american;
}

/// Oxford (Henry) BMR equations — Henry CJK, *Basal metabolic rate studies
/// in humans: measurement and development of new equations*, Public Health
/// Nutrition 8(7A):1133–52, 2005 (doi:10.1079/PHN2005801), **Table 15**:
/// the forms using weight *and* height, which SACN found more accurate
/// than weight alone.
///
///     BMR (MJ/day) = a·W + b·H + c        W in kg, H in **metres**
///
/// The MJ column is the one stored here. The paper's own kcal column
/// disagrees with it for males 3–10 (it prints 74.2·H where the MJ
/// coefficient 1.31 converts to 313), so deriving kcal from the MJ
/// coefficients with a single factor avoids inheriting a per-row typo.
class HenryEquation {
  const HenryEquation._({
    required this.weightCoefficient,
    required this.heightCoefficient,
    required this.constant,
    required this.bandAr,
  });

  /// Coefficient on weight in kg, giving MJ/day.
  final double weightCoefficient;

  /// Coefficient on height in **metres**, giving MJ/day.
  final double heightCoefficient;

  /// MJ/day intercept. Negative in several bands — that is published, not
  /// a sign error.
  final double constant;

  /// The age band this equation was fitted on, for display.
  final String bandAr;

  /// 1 kcal = 4.184 kJ exactly (the thermochemical calorie), so one
  /// megajoule is 1000 / 4.184 kcal.
  static const double kcalPerMegajoule = 1000 / 4.184;

  double megajoules({required double weightKg, required double heightCm}) =>
      (weightCoefficient * weightKg) +
      (heightCoefficient * (heightCm / 100)) +
      constant;

  double kcal({required double weightKg, required double heightCm}) =>
      megajoules(weightKg: weightKg, heightCm: heightCm) * kcalPerMegajoule;

  /// The equation for this patient's age band.
  ///
  /// The published bands are open at the top: a 30-year-old belongs to
  /// 30–60, not 18–30. Ages below zero are treated as the infant band
  /// rather than throwing, because the caller is a live text field.
  static HenryEquation forAge({required Sex sex, required int ageYears}) {
    final table = sex == Sex.male ? _males : _females;
    for (final entry in table) {
      if (ageYears < entry.key) return entry.value;
    }
    return table.last.value;
  }

  // Keyed by the exclusive upper bound of the band; the last entry is 60+
  // and its key is only a sentinel.
  static const _males = <MapEntry<int, HenryEquation>>[
    MapEntry(
      3,
      HenryEquation._(
        weightCoefficient: 0.118,
        heightCoefficient: 3.59,
        constant: -1.55,
        bandAr: '٠–٣ سنوات',
      ),
    ),
    MapEntry(
      10,
      HenryEquation._(
        weightCoefficient: 0.0632,
        heightCoefficient: 1.31,
        constant: 1.28,
        bandAr: '٣–١٠ سنوات',
      ),
    ),
    MapEntry(
      18,
      HenryEquation._(
        weightCoefficient: 0.0651,
        heightCoefficient: 1.11,
        constant: 1.25,
        bandAr: '١٠–١٨ سنة',
      ),
    ),
    MapEntry(
      30,
      HenryEquation._(
        weightCoefficient: 0.0600,
        heightCoefficient: 1.31,
        constant: 0.473,
        bandAr: '١٨–٣٠ سنة',
      ),
    ),
    MapEntry(
      60,
      HenryEquation._(
        weightCoefficient: 0.0476,
        heightCoefficient: 2.26,
        constant: -0.574,
        bandAr: '٣٠–٦٠ سنة',
      ),
    ),
    MapEntry(
      1 << 30,
      HenryEquation._(
        weightCoefficient: 0.0478,
        heightCoefficient: 2.26,
        constant: -1.07,
        bandAr: '٦٠+ سنة',
      ),
    ),
  ];

  static const _females = <MapEntry<int, HenryEquation>>[
    MapEntry(
      3,
      HenryEquation._(
        weightCoefficient: 0.127,
        heightCoefficient: 2.94,
        constant: -1.20,
        bandAr: '٠–٣ سنوات',
      ),
    ),
    MapEntry(
      10,
      HenryEquation._(
        weightCoefficient: 0.0666,
        heightCoefficient: 0.878,
        constant: 1.46,
        bandAr: '٣–١٠ سنوات',
      ),
    ),
    MapEntry(
      18,
      HenryEquation._(
        weightCoefficient: 0.0393,
        heightCoefficient: 1.04,
        constant: 1.93,
        bandAr: '١٠–١٨ سنة',
      ),
    ),
    MapEntry(
      30,
      HenryEquation._(
        weightCoefficient: 0.0433,
        heightCoefficient: 2.57,
        constant: -1.18,
        bandAr: '١٨–٣٠ سنة',
      ),
    ),
    MapEntry(
      60,
      HenryEquation._(
        weightCoefficient: 0.0342,
        heightCoefficient: 2.10,
        constant: -0.0486,
        bandAr: '٣٠–٦٠ سنة',
      ),
    ),
    MapEntry(
      1 << 30,
      HenryEquation._(
        weightCoefficient: 0.0356,
        heightCoefficient: 1.76,
        constant: 0.0448,
        bandAr: '٦٠+ سنة',
      ),
    ),
  ];
}

/// The physical-activity coefficient (PA) in the IOM EER equations.
///
/// PA is *not* a PAL multiplier on a BMR: it sits inside the equation and
/// its value differs by sex, which is why a child needs more than a sex
/// flag to be costed correctly.
///
/// Source: Institute of Medicine, *Dietary Reference Intakes for Energy,
/// Carbohydrate, Fibre, Fat, Fatty Acids, Cholesterol, Protein and Amino
/// Acids* (2002/2005), prediction equations for children 3–18 y.
enum ChildActivity {
  sedentary('قليل الحركة', 1, 1),
  lowActive('خفيف الحركة', 1.13, 1.16),
  active('متوسط الحركة', 1.26, 1.31),
  veryActive('عالي الحركة', 1.42, 1.56);

  const ChildActivity(this.labelAr, this._boys, this._girls);

  final String labelAr;
  final double _boys;
  final double _girls;

  double coefficient(Sex sex) => sex == Sex.male ? _boys : _girls;

  /// The adult activity level with the same name, so a comparison with a
  /// PAL-multiplier method uses the activity the dietitian chose rather
  /// than an unrelated default. The two scales are not numerically
  /// equivalent (PA sits inside EER; a PAL multiplies a BMR).
  ActivityLevel get adultLevel => switch (this) {
    ChildActivity.sedentary => ActivityLevel.sedentary,
    ChildActivity.lowActive => ActivityLevel.light,
    ChildActivity.active => ActivityLevel.moderate,
    ChildActivity.veryActive => ActivityLevel.veryActive,
  };

  /// The child level with the same name as [level]; the adult scale's top
  /// step ("شديد الحركة") has no child step of its own and maps to the
  /// highest one.
  static ChildActivity forAdultLevel(ActivityLevel level) => switch (level) {
    ActivityLevel.sedentary => ChildActivity.sedentary,
    ActivityLevel.light => ChildActivity.lowActive,
    ActivityLevel.moderate => ChildActivity.active,
    ActivityLevel.veryActive ||
    ActivityLevel.extraActive => ChildActivity.veryActive,
  };
}

/// IOM/DRI Estimated Energy Requirement for children, the American
/// paediatric path.
///
/// Unlike every BMR equation in this file, EER already includes activity
/// *and* the energy cost of growth, so it is a total — nothing may be
/// multiplied on top of it.
class IomEer {
  IomEer._();

  /// Youngest age the published child equations cover.
  static const minAgeYears = 3;

  /// The equations run to the 19th birthday; from 19 the adult equation
  /// applies.
  static const maxAgeYears = 18;

  /// Boys:  88.5 − 61.9·age + PA·(26.7·W + 903·H) + growth
  /// Girls: 135.3 − 30.8·age + PA·(10.0·W + 934·H) + growth
  ///
  /// [heightCm] is converted to metres, which is the unit the published
  /// coefficients expect. Growth is +20 kcal/day at 3–8 y and +25 at
  /// 9–18 y.
  static double totalKcal({
    required Sex sex,
    required double weightKg,
    required double heightCm,
    required int ageYears,
    required ChildActivity activity,
  }) {
    final heightM = heightCm / 100;
    final pa = activity.coefficient(sex);
    final growth = ageYears <= 8 ? 20.0 : 25.0;

    if (sex == Sex.male) {
      return 88.5 -
          (61.9 * ageYears) +
          pa * ((26.7 * weightKg) + (903 * heightM)) +
          growth;
    }
    return 135.3 -
        (30.8 * ageYears) +
        pa * ((10.0 * weightKg) + (934 * heightM)) +
        growth;
  }

  static bool covers(int ageYears) =>
      ageYears >= minAgeYears && ageYears <= maxAgeYears;
}

/// What one method works out to for one patient.
class EnergyEstimate {
  const EnergyEstimate({
    required this.method,
    required this.totalKcal,
    required this.basisAr,
    this.restingKcal,
    this.isPediatric = false,
    this.restingLabelAr,
    this.steps = const [],
  });

  final CalcMethod method;

  /// Maintenance energy. The macro split divides a target derived from
  /// this, not this figure itself.
  final double totalKcal;

  /// Resting/basal energy, where the method computes one. Null under the
  /// American paediatric path: EER is a total with no BMR step, and
  /// printing a resting figure there would invent one.
  final double? restingKcal;

  /// What [restingKcal] should be called — "BMR" for Henry and Mifflin.
  final String? restingLabelAr;

  /// Short description of how [totalKcal] was reached, for the results UI.
  final String basisAr;

  /// True when a child equation (or a child age band) produced this.
  final bool isPediatric;

  /// The arithmetic, in order, as the equations performed it.
  final List<CalcStep> steps;
}

/// Chooses the right equation for a patient under a given convention.
class EnergyCalculator {
  EnergyCalculator._();

  /// Age at which the adult equations take over on the American path.
  static const adultFromAge = 19;

  /// BMI with its working, so the results panel can show it beside the
  /// energy steps.
  static CalcStep bmiStep({
    required double weightKg,
    required double heightCm,
  }) {
    final metres = heightCm / 100;
    return CalcStep(
      label: 'مؤشر كتلة الجسم (BMI)',
      expression: '${CalcStep.n(weightKg)} ÷ (${CalcStep.n(metres)})²',
      result: CalcStep.n(
        NutritionMath.bmi(weightKg: weightKg, heightCm: heightCm),
        places: 1,
      ),
      unit: 'كغ/م²',
      source: 'WHO/CDC',
    );
  }

  static EnergyEstimate estimate({
    required CalcMethod method,
    required Sex sex,
    required double weightKg,
    required double heightCm,
    required int ageYears,
    required ActivityLevel activity,
    required ChildActivity childActivity,
  }) {
    final pediatric = ageYears < adultFromAge;

    // The British convention runs one equation family at every age, which
    // is the main reason SACN adopted it — no switch at 18.
    if (method == CalcMethod.british) {
      return _henry(
        sex: sex,
        weightKg: weightKg,
        heightCm: heightCm,
        ageYears: ageYears,
        activity: activity,
        pediatric: pediatric,
      );
    }

    if (pediatric && IomEer.covers(ageYears)) {
      return _eer(
        sex: sex,
        weightKg: weightKg,
        heightCm: heightCm,
        ageYears: ageYears,
        activity: childActivity,
      );
    }

    // Under 3 the American tables have no weight-and-height equation, so
    // rather than extrapolate Mifflin (fitted on 19–78 year olds) down to
    // a toddler, fall back to Henry, which is fitted on 0–3.
    if (pediatric && ageYears < IomEer.minAgeYears) {
      final henry = _henry(
        sex: sex,
        weightKg: weightKg,
        heightCm: heightCm,
        ageYears: ageYears,
        activity: activity,
        pediatric: true,
      );
      return EnergyEstimate(
        method: method,
        totalKcal: henry.totalKcal,
        restingKcal: henry.restingKcal,
        restingLabelAr: henry.restingLabelAr,
        basisAr: 'تحت ٣ سنوات: لا معادلة أمريكية — استُخدمت Henry',
        isPediatric: true,
        steps: [
          const CalcStep(
            label: 'اختيار المعادلة',
            expression: 'العمر < ٣ سنوات',
            result: 'Henry',
            note:
                'معادلة Mifflin مبنية على أعمار ١٩–٧٨ سنة، فمدّها إلى طفل '
                'دون الثالثة خارج نطاقها. Henry مبنية على ٠–٣.',
          ),
          ...henry.steps,
        ],
      );
    }

    // Mifflin-St Jeor: the sex term is the only difference between the two
    // forms, and it is worth showing because it is 166 kcal wide.
    final sexTerm = sex == Sex.male ? 5.0 : -161.0;
    final bmr = NutritionMath.bmr(
      sex: sex,
      weightKg: weightKg,
      heightCm: heightCm,
      ageYears: ageYears,
    );
    final tdee = NutritionMath.tdee(bmr: bmr, activity: activity);

    return EnergyEstimate(
      method: method,
      restingKcal: bmr,
      restingLabelAr: 'BMR — Mifflin-St Jeor',
      totalKcal: tdee,
      basisAr: 'Mifflin-St Jeor × ${activity.factor} (${activity.labelAr})',
      isPediatric: pediatric,
      steps: [
        CalcStep(
          label: 'الأيض الأساسي (BMR)',
          expression:
              '10×${CalcStep.n(weightKg)} + 6.25×${CalcStep.n(heightCm)} '
              '− 5×$ageYears ${CalcStep.signed(sexTerm)}',
          result: CalcStep.n(bmr),
          unit: 'سعرة',
          note:
              'حدّ الجنس ${CalcStep.signed(sexTerm)} سعرة '
              '(${sex.labelAr}) — الفرق بين الصيغتين ١٦٦ سعرة',
          source: 'Mifflin-St Jeor 1990',
        ),
        CalcStep(
          label: 'سعرات الثبات (TDEE)',
          expression: '${CalcStep.n(bmr)} × ${activity.factor}',
          result: CalcStep.n(tdee),
          unit: 'سعرة',
          note: 'عامل النشاط: ${activity.labelAr}',
        ),
      ],
    );
  }

  static EnergyEstimate _henry({
    required Sex sex,
    required double weightKg,
    required double heightCm,
    required int ageYears,
    required ActivityLevel activity,
    required bool pediatric,
  }) {
    final equation = HenryEquation.forAge(sex: sex, ageYears: ageYears);
    final mj = equation.megajoules(weightKg: weightKg, heightCm: heightCm);
    final bmr = equation.kcal(weightKg: weightKg, heightCm: heightCm);
    final total = bmr * activity.factor;
    final metres = heightCm / 100;

    return EnergyEstimate(
      method: CalcMethod.british,
      restingKcal: bmr,
      restingLabelAr: 'BMR — Henry ${equation.bandAr}',
      totalKcal: total,
      basisAr: 'Henry ${equation.bandAr} × ${activity.factor}',
      isPediatric: pediatric,
      steps: [
        CalcStep(
          label: 'الأيض الأساسي بالميغاجول',
          expression:
              '${CalcStep.n(equation.weightCoefficient, places: 4)}'
              '×${CalcStep.n(weightKg)} + '
              '${CalcStep.n(equation.heightCoefficient, places: 3)}'
              '×${CalcStep.n(metres)} '
              '${CalcStep.signed(equation.constant, places: 4)}',
          result: CalcStep.n(mj, places: 3),
          unit: 'ميغاجول/يوم',
          note: 'الطول بالأمتار لا بالسنتيمترات في هذه المعادلة',
          source: 'Henry 2005 — جدول ١٥ · ${equation.bandAr} · ${sex.labelAr}',
        ),
        CalcStep(
          label: 'تحويل إلى سعرات',
          expression:
              '${CalcStep.n(mj, places: 3)} × '
              '${CalcStep.n(HenryEquation.kcalPerMegajoule)}',
          result: CalcStep.n(bmr),
          unit: 'سعرة',
          note:
              'المعاملات مخزّنة بالميغاجول لا بالسعرات: عمود السعرات في '
              'الورقة الأصلية فيه خطأ مطبعي (ذكور ٣–١٠). '
              '١ سعرة = ٤.١٨٤ كيلوجول بالتعريف.',
        ),
        CalcStep(
          label: 'سعرات الثبات',
          expression: '${CalcStep.n(bmr)} × ${activity.factor}',
          result: CalcStep.n(total),
          unit: 'سعرة',
          note: 'عامل النشاط: ${activity.labelAr}',
        ),
      ],
    );
  }

  static EnergyEstimate _eer({
    required Sex sex,
    required double weightKg,
    required double heightCm,
    required int ageYears,
    required ChildActivity activity,
  }) {
    final metres = heightCm / 100;
    final pa = activity.coefficient(sex);
    final growth = ageYears <= 8 ? 20.0 : 25.0;
    final male = sex == Sex.male;

    // Broken into its three published terms rather than one long line,
    // because that is how the equation is actually structured and it is
    // the only way the PA coefficient's placement is visible.
    final ageTerm = male ? 88.5 - (61.9 * ageYears) : 135.3 - (30.8 * ageYears);
    final bodyTerm = male
        ? (26.7 * weightKg) + (903 * metres)
        : (10.0 * weightKg) + (934 * metres);
    final activeTerm = pa * bodyTerm;
    final total = IomEer.totalKcal(
      sex: sex,
      weightKg: weightKg,
      heightCm: heightCm,
      ageYears: ageYears,
      activity: activity,
    );

    return EnergyEstimate(
      method: CalcMethod.american,
      totalKcal: total,
      basisAr: 'IOM EER — ${activity.labelAr} (PA ×$pa) + طاقة النمو',
      isPediatric: true,
      steps: [
        CalcStep(
          label: 'حدّ العمر',
          expression: male ? '88.5 − 61.9×$ageYears' : '135.3 − 30.8×$ageYears',
          result: CalcStep.n(ageTerm),
          unit: 'سعرة',
          source:
              'IOM DRI 2002/2005 — ${male ? 'أولاد' : 'بنات'} '
              '${ageYears <= 8 ? '٣–٨' : '٩–١٨'} سنة',
        ),
        CalcStep(
          label: 'حدّ الوزن والطول',
          expression: male
              ? '26.7×${CalcStep.n(weightKg)} + 903×${CalcStep.n(metres)}'
              : '10.0×${CalcStep.n(weightKg)} + 934×${CalcStep.n(metres)}',
          result: CalcStep.n(bodyTerm),
          unit: 'سعرة',
          note: 'الطول بالأمتار',
        ),
        CalcStep(
          label: 'ضرب معامل النشاط (PA)',
          expression: '$pa × ${CalcStep.n(bodyTerm)}',
          result: CalcStep.n(activeTerm),
          unit: 'سعرة',
          note:
              'PA يضرب هذا الحدّ فقط، لا المعادلة كلها — ويختلف بين '
              'الأولاد والبنات، فالجنس وحده لا يكفي.',
        ),
        CalcStep(
          label: 'طاقة النمو',
          expression: CalcStep.signed(growth),
          result: CalcStep.n(growth),
          unit: 'سعرة',
          note: '+٢٠ للأعمار ٣–٨ و +٢٥ للأعمار ٩–١٨',
        ),
        CalcStep(
          label: 'الطاقة الكلية (EER)',
          expression:
              '${CalcStep.n(ageTerm)} + ${CalcStep.n(activeTerm)} '
              '+ ${CalcStep.n(growth)}',
          result: CalcStep.n(total),
          unit: 'سعرة',
          note:
              'EER طاقة كلية أصلًا — تشمل النشاط والنمو، فلا يُضرب عليها '
              'عامل نشاط آخر.',
        ),
      ],
    );
  }
}
