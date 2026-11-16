import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/nutrition/nutrition_math.dart';

/// The numbers here are worked by hand from the published equations rather
/// than copied from the implementation, so the test fails if a constant is
/// ever "tidied up".
void main() {
  group('BMI', () {
    test('kg / m² on a known case', () {
      // 80 kg at 1.80 m -> 80 / 3.24 = 24.691...
      expect(
        NutritionMath.bmi(weightKg: 80, heightCm: 180),
        closeTo(24.691, 0.001),
      );
    });

    test('WHO bands, including the exact boundaries', () {
      expect(NutritionMath.bmiBand(18.49), BmiBand.underweight);
      // 18.5 belongs to normal, 25.0 does not.
      expect(NutritionMath.bmiBand(18.5), BmiBand.normal);
      expect(NutritionMath.bmiBand(24.99), BmiBand.normal);
      expect(NutritionMath.bmiBand(25), BmiBand.overweight);
      expect(NutritionMath.bmiBand(29.99), BmiBand.overweight);
      expect(NutritionMath.bmiBand(30), BmiBand.obese1);
      expect(NutritionMath.bmiBand(35), BmiBand.obese2);
      expect(NutritionMath.bmiBand(40), BmiBand.obese3);
    });
  });

  group('Mifflin-St Jeor BMR', () {
    test('male: 10(80) + 6.25(180) - 5(30) + 5 = 1780', () {
      expect(
        NutritionMath.bmr(
          sex: Sex.male,
          weightKg: 80,
          heightCm: 180,
          ageYears: 30,
        ),
        closeTo(1780, 0.001),
      );
    });

    test('female: 10(65) + 6.25(165) - 5(30) - 161 = 1370.25', () {
      expect(
        NutritionMath.bmr(
          sex: Sex.female,
          weightKg: 65,
          heightCm: 165,
          ageYears: 30,
        ),
        closeTo(1370.25, 0.001),
      );
    });

    test('the sex term is the only difference, and it is 166 kcal', () {
      double forSex(Sex sex) => NutritionMath.bmr(
        sex: sex,
        weightKg: 70,
        heightCm: 170,
        ageYears: 40,
      );
      expect(forSex(Sex.male) - forSex(Sex.female), closeTo(166, 0.001));
    });
  });

  group('activity factors', () {
    test('all five published rungs are present and in order', () {
      expect(ActivityLevel.values.map((a) => a.factor).toList(), [
        1.2,
        1.375,
        1.55,
        1.725,
        1.9,
      ]);
    });

    test('TDEE multiplies BMR by the factor', () {
      expect(
        NutritionMath.tdee(bmr: 1780, activity: ActivityLevel.moderate),
        closeTo(2759, 0.001),
      );
    });
  });

  group('calorie target', () {
    test('a 500 kcal daily deficit is about half a kilo a week', () {
      // (-500 * 7) / 7700 = -0.4545 kg
      expect(
        NutritionMath.weeklyWeightChangeKg(-500),
        closeTo(-0.4545, 0.0001),
      );
    });

    test('maintenance means no projected change', () {
      expect(NutritionMath.weeklyWeightChangeKg(0), 0);
    });

    test('goal presets are symmetric around maintenance', () {
      expect(CalorieGoal.values.map((g) => g.delta).toList(), [
        -500,
        -250,
        0,
        250,
        500,
      ]);
    });
  });

  group('macros', () {
    const split = MacroSplit(
      proteinPercent: 30,
      carbPercent: 40,
      fatPercent: 30,
    );

    test('protein and carbs at 4 kcal/g, fat at 9', () {
      // 2000 kcal: 30% -> 600/4 = 150 g protein; 40% -> 800/4 = 200 g carb;
      // 30% -> 600/9 = 66.67 g fat.
      expect(split.proteinGrams(2000), closeTo(150, 0.001));
      expect(split.carbGrams(2000), closeTo(200, 0.001));
      expect(split.fatGrams(2000), closeTo(66.667, 0.001));
    });

    test('grams convert back to the original calories', () {
      const calories = 2200.0;
      final back =
          split.proteinGrams(calories) * NutritionMath.proteinKcalPerGram +
          split.carbGrams(calories) * NutritionMath.carbKcalPerGram +
          split.fatGrams(calories) * NutritionMath.fatKcalPerGram;
      expect(back, closeTo(calories, 0.001));
    });

    test('a split that does not total 100% is rejected', () {
      expect(split.isValid, isTrue);
      expect(
        const MacroSplit(
          proteinPercent: 30,
          carbPercent: 40,
          fatPercent: 40,
        ).isValid,
        isFalse,
      );
    });
  });
}
