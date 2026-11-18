import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/nutrition/calc_step.dart';
import 'package:nutri_flow/core/nutrition/energy_calculator.dart';
import 'package:nutri_flow/core/nutrition/nutrition_math.dart';
import 'package:nutri_flow/l10n/app_calc_text.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';

/// Worked by hand from Henry 2005 Table 15 and the IOM 2002/2005 child
/// equations, not copied from the implementation, so the test fails if a
/// coefficient is ever "tidied up".
final AppLocalizations _ar = lookupAppLocalizations(const Locale('ar'));
final _text = AppCalcText(_ar);

void main() {
  group('Henry (Oxford) BMR', () {
    test('male 30-60: 0.0476(80) + 2.26(1.75) - 0.574 = 7.189 MJ', () {
      final eq = HenryEquation.forAge(sex: Sex.male, ageYears: 35);
      expect(
        eq.megajoules(weightKg: 80, heightCm: 175),
        closeTo(7.189, 0.0005),
      );
      // 7.189 MJ x (1000 / 4.184) kcal/MJ
      expect(eq.kcal(weightKg: 80, heightCm: 175), closeTo(1718.21, 0.05));
    });

    test('female 30-60: 0.0342(65) + 2.10(1.65) - 0.0486 = 5.6394 MJ', () {
      final eq = HenryEquation.forAge(sex: Sex.female, ageYears: 30);
      expect(
        eq.megajoules(weightKg: 65, heightCm: 165),
        closeTo(5.6394, 0.0005),
      );
      expect(eq.kcal(weightKg: 65, heightCm: 165), closeTo(1347.85, 0.05));
    });

    test('bands are open at the top: 30 is 30-60, 29 is 18-30', () {
      // Female 18-30 is 0.0433W + 2.57H - 1.18, a different equation.
      final younger = HenryEquation.forAge(sex: Sex.female, ageYears: 29);
      expect(
        younger.megajoules(weightKg: 65, heightCm: 165),
        closeTo(5.875, 0.0005),
      );
      final older = HenryEquation.forAge(sex: Sex.female, ageYears: 30);
      expect(
        older.megajoules(weightKg: 65, heightCm: 165),
        isNot(closeTo(5.875, 0.001)),
      );
    });

    test('every band and sex is reachable and gives a positive BMR', () {
      for (final sex in Sex.values) {
        for (final age in [1, 5, 14, 22, 45, 70]) {
          final eq = HenryEquation.forAge(sex: sex, ageYears: age);
          // A plausible body for that age, just to check sign and wiring.
          final kg = age < 3 ? 12.0 : (age < 10 ? 25.0 : 60.0);
          final cm = age < 3 ? 85.0 : (age < 10 ? 120.0 : 165.0);
          expect(
            eq.kcal(weightKg: kg, heightCm: cm),
            greaterThan(0),
            reason: '$sex at $age',
          );
        }
      }
    });

    test('negative intercepts are published, not sign errors', () {
      // Males 0-3 is 0.118W + 3.59H - 1.55.
      final infant = HenryEquation.forAge(sex: Sex.male, ageYears: 1);
      expect(
        infant.megajoules(weightKg: 10, heightCm: 75),
        closeTo(0.118 * 10 + 3.59 * 0.75 - 1.55, 1e-9),
      );
    });
  });

  group('IOM EER for children', () {
    test('girl 10y, 35 kg, 140 cm, low active -> 1775.1 kcal', () {
      // 135.3 - 30.8(10) + 1.16(10.0(35) + 934(1.40)) + 25
      expect(
        IomEer.totalKcal(
          sex: Sex.female,
          weightKg: 35,
          heightCm: 140,
          ageYears: 10,
          activity: ChildActivity.lowActive,
        ),
        closeTo(1775.116, 0.01),
      );
    });

    test('boy 7y, 25 kg, 120 cm, active -> 1881.6 kcal', () {
      // 88.5 - 61.9(7) + 1.26(26.7(25) + 903(1.20)) + 20
      expect(
        IomEer.totalKcal(
          sex: Sex.male,
          weightKg: 25,
          heightCm: 120,
          ageYears: 7,
          activity: ChildActivity.active,
        ),
        closeTo(1881.586, 0.01),
      );
    });

    test('growth allowance steps from +20 to +25 between 8 and 9', () {
      double at(int age) => IomEer.totalKcal(
        sex: Sex.male,
        weightKg: 30,
        heightCm: 130,
        ageYears: age,
        activity: ChildActivity.sedentary,
      );
      // One year of age costs 61.9 kcal, and the growth term adds 5 back.
      expect(at(8) - at(9), closeTo(61.9 - 5, 0.01));
    });

    test('the activity coefficient differs by sex', () {
      expect(ChildActivity.veryActive.coefficient(Sex.male), 1.42);
      expect(ChildActivity.veryActive.coefficient(Sex.female), 1.56);
      // Sedentary is the one level where they agree.
      expect(
        ChildActivity.sedentary.coefficient(Sex.male),
        ChildActivity.sedentary.coefficient(Sex.female),
      );
    });

    test('covers 3 to 18 inclusive', () {
      expect(IomEer.covers(2), isFalse);
      expect(IomEer.covers(3), isTrue);
      expect(IomEer.covers(18), isTrue);
      expect(IomEer.covers(19), isFalse);
    });
  });

  group('EnergyCalculator method routing', () {
    EnergyEstimate run({
      required CalcMethod method,
      required int age,
      Sex sex = Sex.female,
    }) => EnergyCalculator.estimate(
      text: _text,
      method: method,
      sex: sex,
      weightKg: 60,
      heightCm: 160,
      ageYears: age,
      activity: ActivityLevel.moderate,
      childActivity: ChildActivity.lowActive,
    );

    test('American adult uses Mifflin x activity', () {
      final e = run(method: CalcMethod.american, age: 30);
      final bmr = NutritionMath.bmr(
        sex: Sex.female,
        weightKg: 60,
        heightCm: 160,
        ageYears: 30,
      );
      expect(e.restingKcal, closeTo(bmr, 0.001));
      expect(e.totalKcal, closeTo(bmr * 1.55, 0.001));
      expect(e.isPediatric, isFalse);
    });

    test('American child uses EER and reports no resting figure', () {
      final e = run(method: CalcMethod.american, age: 12);
      expect(e.isPediatric, isTrue);
      // EER is already a total; inventing a BMR for it would be wrong.
      expect(e.restingKcal, isNull);
      expect(
        e.totalKcal,
        closeTo(
          IomEer.totalKcal(
            sex: Sex.female,
            weightKg: 60,
            heightCm: 160,
            ageYears: 12,
            activity: ChildActivity.lowActive,
          ),
          0.001,
        ),
      );
    });

    test('American under 3 falls back to Henry rather than extrapolating', () {
      final e = run(method: CalcMethod.american, age: 2);
      expect(e.isPediatric, isTrue);
      expect(e.restingKcal, isNotNull);
      expect(e.basis, contains('Henry'));
    });

    test('British uses Henry at every age, with no switch at 18', () {
      for (final age in [8, 17, 18, 19, 40]) {
        final e = run(method: CalcMethod.british, age: age);
        expect(e.restingKcal, isNotNull, reason: 'age $age');
        expect(e.basis, contains('Henry'), reason: 'age $age');
        final eq = HenryEquation.forAge(sex: Sex.female, ageYears: age);
        expect(
          e.restingKcal,
          closeTo(eq.kcal(weightKg: 60, heightCm: 160), 0.001),
        );
        expect(e.totalKcal, closeTo(e.restingKcal! * 1.55, 0.001));
      }
    });

    test('adult threshold is the 19th birthday on the American path', () {
      expect(run(method: CalcMethod.american, age: 18).restingKcal, isNull);
      expect(run(method: CalcMethod.american, age: 19).restingKcal, isNotNull);
    });
  });

  group('emitted steps', () {
    EnergyEstimate run({
      required CalcMethod method,
      required int age,
      Sex sex = Sex.female,
    }) => EnergyCalculator.estimate(
      text: _text,
      method: method,
      sex: sex,
      weightKg: 60,
      heightCm: 160,
      ageYears: age,
      activity: ActivityLevel.moderate,
      childActivity: ChildActivity.lowActive,
    );

    test('every path publishes its arithmetic', () {
      for (final method in CalcMethod.values) {
        for (final age in [2, 7, 14, 30, 70]) {
          final e = run(method: method, age: age);
          expect(e.steps, isNotEmpty, reason: '$method at $age');
          for (final step in e.steps) {
            expect(step.label, isNotEmpty);
            expect(step.expression, isNotEmpty);
            expect(step.result, isNotEmpty);
          }
        }
      }
    });

    test('the final step agrees with the total it explains', () {
      // The steps exist so a dietitian can check the number that was
      // used. A displayed sum that disagrees with it would be worse than
      // showing nothing, so this is the guard that matters most.
      for (final method in CalcMethod.values) {
        for (final age in [2, 7, 14, 30, 70]) {
          final e = run(method: method, age: age);
          expect(
            e.steps.last.result,
            CalcStep.n(e.totalKcal),
            reason: '$method at $age',
          );
        }
      }
    });

    test('Mifflin shows the sex term, which is the whole 166 kcal gap', () {
      final female = run(method: CalcMethod.american, age: 30);
      expect(female.steps.first.expression, contains('− 161'));
      final male = run(method: CalcMethod.american, age: 30, sex: Sex.male);
      expect(male.steps.first.expression, contains('+ 5'));
    });

    test('Henry shows megajoules before kcal, and says why', () {
      final e = run(method: CalcMethod.british, age: 30);
      expect(e.steps.first.unit, contains('ميغاجول'));
      // The stored coefficients are the MJ ones precisely because the
      // paper's kcal column carries a typo; the step says so.
      expect(e.steps[1].note, contains('خطأ مطبعي'));
      expect(e.steps.first.source, contains('Henry 2005'));
    });

    test('EER breaks into its published terms and flags the PA placement', () {
      final e = run(method: CalcMethod.american, age: 12);
      expect(e.steps.length, 5);
      final pa = e.steps.firstWhere((x) => x.label.contains('PA'));
      expect(pa.note, contains('لا المعادلة كلها'));
      // EER is a total; nothing may multiply it.
      expect(e.steps.last.note, contains('لا يُضرب'));
    });

    test('the under-3 fallback explains itself before the Henry steps', () {
      final e = run(method: CalcMethod.american, age: 2);
      expect(e.steps.first.result, 'Henry');
      expect(e.steps.first.note, contains('١٩–٧٨'));
      expect(e.steps.length, greaterThan(1));
    });

    test('BMI carries its own working', () {
      final step = EnergyCalculator.bmiStep(
        text: _text,
        weightKg: 80,
        heightCm: 180,
      );
      expect(step.expression, contains('1.8'));
      expect(step.result, '24.7');
      expect(step.unit, 'كغ/م²');
    });
  });

  group('CalcMethod', () {
    test('carries the carbohydrate counting unit', () {
      expect(CalcMethod.american.carbPortionGrams, 15);
      expect(CalcMethod.british.carbPortionGrams, 10);
    });

    test('other() flips between the two', () {
      expect(CalcMethod.american.other, CalcMethod.british);
      expect(CalcMethod.british.other, CalcMethod.american);
    });
  });

  group('activity scales', () {
    test('each child PA level maps to the adult level of the same name '
        'and back', () {
      for (final a in ChildActivity.values) {
        expect(a.adultLevel.label(_ar), a.label(_ar));
        expect(ChildActivity.forAdultLevel(a.adultLevel), a);
      }
      expect(
        ChildActivity.forAdultLevel(ActivityLevel.extraActive),
        ChildActivity.veryActive,
      );
    });
  });
}
