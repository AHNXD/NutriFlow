import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/day_meal.dart';
import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/nutrition/calc_step.dart';
import 'package:nutri_flow/core/nutrition/energy_calculator.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/core/nutrition/nutrition_math.dart';
import 'package:nutri_flow/l10n/app_calc_text.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';

final AppLocalizations _ar = lookupAppLocalizations(const Locale('ar'));
final AppLocalizations _en = lookupAppLocalizations(const Locale('en'));
final _arabic = RegExp('[؀-ۿ]');

/// Every step the calculators can emit, for one language.
List<CalcStep> _allSteps(AppLocalizations l10n) {
  final text = AppCalcText(l10n);
  EnergyEstimate run(CalcMethod method, int age, Sex sex) =>
      EnergyCalculator.estimate(
        text: text,
        method: method,
        sex: sex,
        weightKg: 60,
        heightCm: 160,
        ageYears: age,
        activity: ActivityLevel.moderate,
        childActivity: ChildActivity.active,
      );
  final (grams, macroSteps) = MacroGrams.fromSplit(
    text: text,
    kcal: 2000,
    split: const MacroSplit(
      proteinPercent: 30,
      carbPercent: 40,
      fatPercent: 30,
    ),
  );
  return [
    EnergyCalculator.bmiStep(text: text, weightKg: 80, heightCm: 180),
    for (final method in CalcMethod.values)
      for (final age in const [2, 6, 12, 40])
        for (final sex in Sex.values) ...run(method, age, sex).steps,
    ...macroSteps,
    ...ExchangeSolver.solve(
      text: text,
      target: grams,
      milkExchanges: 9,
      vegetableExchanges: 3,
      fruitExchanges: 3,
      carbPortionGrams: 10,
    ).steps,
  ];
}

void main() {
  test('the working reads in English with no Arabic left in it', () {
    for (final step in _allSteps(_en)) {
      for (final part in [step.label, step.unit, step.note, step.source]) {
        expect(part ?? '', isNot(matches(_arabic)), reason: step.label);
      }
    }
  });

  test('the Arabic working keeps its published wording', () {
    final henry = EnergyCalculator.estimate(
      text: AppCalcText(_ar),
      method: CalcMethod.british,
      sex: Sex.male,
      weightKg: 80,
      heightCm: 175,
      ageYears: 35,
      activity: ActivityLevel.moderate,
      childActivity: ChildActivity.active,
    );
    expect(henry.restingLabel, 'BMR — Henry ٣٠–٦٠ سنة');
    expect(henry.basis, 'Henry ٣٠–٦٠ سنة × 1.55');
    expect(henry.steps.first.source, 'Henry 2005 — جدول ١٥ · ٣٠–٦٠ سنة · ذكر');
    expect(henry.steps.last.note, 'عامل النشاط: متوسط الحركة');
  });

  test('every label has an English and an Arabic name', () {
    final labels = <String Function(AppLocalizations)>[
      for (final v in MealType.values) v.label,
      for (final v in ActivityLevel.values) v.label,
      for (final v in ActivityLevel.values) v.description,
      for (final v in BmiBand.values) v.label,
      for (final v in CalorieGoal.values) v.label,
      for (final v in CalcMethod.values) v.label,
      for (final v in HenryAgeBand.values) v.label,
      for (final v in MilkFat.values) v.label,
      for (final v in MeatFat.values) v.label,
      for (final v in ExchangeGroup.values) v.label,
    ];
    for (final label in labels) {
      expect(label(_en), isNot(matches(_arabic)));
      expect(label(_ar), matches(_arabic));
    }
  });

  test('a food summary and repeated meal blocks read in either language', () {
    const food = ExchangeFood(
      id: 'f',
      name: 'x',
      allocations: [
        ExchangeAllocation(group: ExchangeGroup.starch, count: 2),
        ExchangeAllocation(group: ExchangeGroup.fat, count: 0.5),
      ],
    );
    expect(food.summary(_en), '2 Starch · 0.5 Fat');
    expect(food.summary(_ar), '2 نشويات · 0.5 دهون');

    DayMeal b(String id, int p) =>
        DayMeal(id: id, planDayId: 'd', mealType: MealType.snack, position: p);
    expect(dayMealLabels([b('1', 0), b('2', 1)], _en), {
      '1': 'Snack 1',
      '2': 'Snack 2',
    });
  });
}
