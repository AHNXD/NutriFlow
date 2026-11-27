/// Display names for the app's enums and the display strings built from
/// core data, in the app's language.
///
/// Core (`lib/core/**`) is pure Dart and holds no display text: its enums
/// carry stored values and numbers only. Everything a user reads about them
/// is resolved here from [AppLocalizations].
library;

import 'package:nutri_flow/core/models/day_meal.dart';
import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/core/models/food_list_item.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/measurement_kind.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/models/plan_style.dart';
import 'package:nutri_flow/core/models/tip.dart';
import 'package:nutri_flow/core/nutrition/energy_calculator.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/core/nutrition/nutrition_math.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/pdf_theme.dart';

extension MealTypeLabel on MealType {
  String label(AppLocalizations l10n) => switch (this) {
    MealType.breakfast => l10n.coreMealTypeBreakfast,
    MealType.lunch => l10n.coreMealTypeLunch,
    MealType.dinner => l10n.coreMealTypeDinner,
    MealType.salad => l10n.coreMealTypeSalad,
    MealType.snack => l10n.coreMealTypeSnack,
    MealType.drink => l10n.coreMealTypeDrink,
  };
}

extension TipCategoryLabel on TipCategory {
  String label(AppLocalizations l10n) => switch (this) {
    TipCategory.general => l10n.coreTipCategoryGeneral,
    TipCategory.hunger => l10n.coreTipCategoryHunger,
    TipCategory.hydration => l10n.coreTipCategoryHydration,
    TipCategory.motivation => l10n.coreTipCategoryMotivation,
  };
}

extension FoodListTypeLabel on FoodListType {
  String label(AppLocalizations l10n) => switch (this) {
    FoodListType.allowed => l10n.coreFoodListAllowed,
    FoodListType.forbidden => l10n.coreFoodListForbidden,
  };
}

extension PatientSexLabel on PatientSex {
  String label(AppLocalizations l10n) => switch (this) {
    PatientSex.male => l10n.coreSexMale,
    PatientSex.female => l10n.coreSexFemale,
  };
}

extension PatientGoalLabel on PatientGoal {
  String label(AppLocalizations l10n) => switch (this) {
    PatientGoal.lose => l10n.corePatientGoalLose,
    PatientGoal.maintain => l10n.corePatientGoalMaintain,
    PatientGoal.gain => l10n.corePatientGoalGain,
    PatientGoal.other => l10n.corePatientGoalOther,
  };
}

extension SexLabel on Sex {
  String label(AppLocalizations l10n) => switch (this) {
    Sex.male => l10n.coreSexMale,
    Sex.female => l10n.coreSexFemale,
  };
}

extension ActivityLevelLabel on ActivityLevel {
  String label(AppLocalizations l10n) => switch (this) {
    ActivityLevel.sedentary => l10n.coreActivitySedentary,
    ActivityLevel.light => l10n.coreActivityLight,
    ActivityLevel.moderate => l10n.coreActivityModerate,
    ActivityLevel.veryActive => l10n.coreActivityVeryActive,
    ActivityLevel.extraActive => l10n.coreActivityExtraActive,
  };

  /// What the level means in exercise, e.g. "Light exercise 1–3 days a
  /// week". The Arabic text carries Arabic-Indic digits: wrap it in
  /// `Format.latin` where the design wants Latin digits.
  String description(AppLocalizations l10n) => switch (this) {
    ActivityLevel.sedentary => l10n.coreActivitySedentaryDescription,
    ActivityLevel.light => l10n.coreActivityLightDescription,
    ActivityLevel.moderate => l10n.coreActivityModerateDescription,
    ActivityLevel.veryActive => l10n.coreActivityVeryActiveDescription,
    ActivityLevel.extraActive => l10n.coreActivityExtraActiveDescription,
  };
}

/// A child's activity is named like the adult level it maps to.
extension ChildActivityLabel on ChildActivity {
  String label(AppLocalizations l10n) => adultLevel.label(l10n);
}

extension BmiBandLabel on BmiBand {
  String label(AppLocalizations l10n) => switch (this) {
    BmiBand.underweight => l10n.coreBmiUnderweight,
    BmiBand.normal => l10n.coreBmiNormal,
    BmiBand.overweight => l10n.coreBmiOverweight,
    BmiBand.obese1 => l10n.coreBmiObese1,
    BmiBand.obese2 => l10n.coreBmiObese2,
    BmiBand.obese3 => l10n.coreBmiObese3,
  };
}

extension MeasurementKindLabel on MeasurementKind {
  String label(AppLocalizations l10n) => switch (this) {
    MeasurementKind.weight => l10n.measureWeight,
    MeasurementKind.height => l10n.measureHeight,
    MeasurementKind.targetWeight => l10n.measureTargetWeight,
    MeasurementKind.waist => l10n.measureWaist,
    MeasurementKind.hip => l10n.measureHip,
    MeasurementKind.neck => l10n.measureNeck,
    MeasurementKind.chest => l10n.measureChest,
    MeasurementKind.arm => l10n.measureArm,
    MeasurementKind.thigh => l10n.measureThigh,
    MeasurementKind.calf => l10n.measureCalf,
    MeasurementKind.bodyFat => l10n.measureBodyFat,
    MeasurementKind.fatMass => l10n.measureFatMass,
    MeasurementKind.muscleMass => l10n.measureMuscleMass,
    MeasurementKind.bodyWater => l10n.measureBodyWater,
    MeasurementKind.boneMass => l10n.measureBoneMass,
    MeasurementKind.visceralFat => l10n.measureVisceralFat,
    MeasurementKind.bmr => l10n.measureBmr,
    MeasurementKind.systolic => l10n.measureSystolic,
    MeasurementKind.diastolic => l10n.measureDiastolic,
    MeasurementKind.restingHr => l10n.measureRestingHr,
  };

  /// The unit after a value; null for a plain level.
  String? unitLabel(AppLocalizations l10n) => unit.label(l10n);
}

extension MeasurementUnitLabel on MeasurementUnit {
  String? label(AppLocalizations l10n) => switch (this) {
    MeasurementUnit.kg => l10n.unitKg,
    MeasurementUnit.cm => l10n.unitCm,
    MeasurementUnit.percent => l10n.patientsPercentUnit,
    MeasurementUnit.kcalPerDay => l10n.unitKcalPerDay,
    MeasurementUnit.mmHg => l10n.unitMmHg,
    MeasurementUnit.bpm => l10n.unitBpm,
    MeasurementUnit.none => null,
  };
}

extension MeasurementGroupLabel on MeasurementGroup {
  String label(AppLocalizations l10n) => switch (this) {
    MeasurementGroup.basic => l10n.measureGroupBasic,
    MeasurementGroup.circumferences => l10n.measureGroupCircumferences,
    MeasurementGroup.composition => l10n.measureGroupComposition,
    MeasurementGroup.other => l10n.measureGroupOther,
  };
}

extension CalorieGoalLabel on CalorieGoal {
  String label(AppLocalizations l10n) => switch (this) {
    CalorieGoal.loseFast => l10n.coreCalorieGoalLoseFast,
    CalorieGoal.loseSlow => l10n.coreCalorieGoalLoseSlow,
    CalorieGoal.maintain => l10n.coreCalorieGoalMaintain,
    CalorieGoal.gainSlow => l10n.coreCalorieGoalGainSlow,
    CalorieGoal.gainFast => l10n.coreCalorieGoalGainFast,
  };
}

extension CalcMethodLabel on CalcMethod {
  String label(AppLocalizations l10n) => switch (this) {
    CalcMethod.american => l10n.coreCalcMethodAmerican,
    CalcMethod.british => l10n.coreCalcMethodBritish,
  };
}

extension HenryAgeBandLabel on HenryAgeBand {
  String label(AppLocalizations l10n) => switch (this) {
    HenryAgeBand.upTo3 => l10n.coreHenryBandUpTo3,
    HenryAgeBand.from3To10 => l10n.coreHenryBandFrom3To10,
    HenryAgeBand.from10To18 => l10n.coreHenryBandFrom10To18,
    HenryAgeBand.from18To30 => l10n.coreHenryBandFrom18To30,
    HenryAgeBand.from30To60 => l10n.coreHenryBandFrom30To60,
    HenryAgeBand.from60 => l10n.coreHenryBandFrom60,
  };
}

extension MilkFatLabel on MilkFat {
  String label(AppLocalizations l10n) => switch (this) {
    MilkFat.skim => l10n.coreMilkFatSkim,
    MilkFat.lowFat => l10n.coreMilkFatLowFat,
    MilkFat.whole => l10n.coreMilkFatWhole,
  };
}

extension MeatFatLabel on MeatFat {
  String label(AppLocalizations l10n) => switch (this) {
    MeatFat.veryLean => l10n.coreMeatFatVeryLean,
    MeatFat.lean => l10n.coreMeatFatLean,
    MeatFat.mediumFat => l10n.coreMeatFatMediumFat,
    MeatFat.highFat => l10n.coreMeatFatHighFat,
  };
}

extension ExchangeGroupLabel on ExchangeGroup {
  String label(AppLocalizations l10n) => switch (this) {
    ExchangeGroup.milk => l10n.coreExchangeGroupMilk,
    ExchangeGroup.vegetable => l10n.coreExchangeGroupVegetable,
    ExchangeGroup.fruit => l10n.coreExchangeGroupFruit,
    ExchangeGroup.starch => l10n.coreExchangeGroupStarch,
    ExchangeGroup.meat => l10n.coreExchangeGroupMeat,
    ExchangeGroup.fat => l10n.coreExchangeGroupFat,
  };
}

extension PlanStyleLabel on PlanStyle {
  String label(AppLocalizations l10n) => switch (this) {
    PlanStyle.recipes => l10n.planStyleRecipes,
    PlanStyle.portions => l10n.planStylePortions,
    PlanStyle.mixed => l10n.planStyleMixed,
  };

  /// One line on what the style means.
  String hint(AppLocalizations l10n) => switch (this) {
    PlanStyle.recipes => l10n.planStyleRecipesHint,
    PlanStyle.portions => l10n.planStylePortionsHint,
    PlanStyle.mixed => l10n.planStyleMixedHint,
  };
}

extension MealFoodItemLabel on MealFoodItem {
  /// What a portion is called: the food's copied name, or (a portion of
  /// a group with no food chosen) the group's name in the app's language.
  String displayName(AppLocalizations l10n) {
    final n = name?.trim();
    if (n != null && n.isNotEmpty) return n;
    return exchangeGroup?.label(l10n) ?? l10n.planBuilderMealFallback;
  }
}

/// "2 Starch · 1 Protein" for exchange totals. With [keepItemsTogether],
/// a line that wraps breaks only between groups, never inside "2 Starch".
String exchangeList(
  Iterable<ExchangeAllocation> totals,
  AppLocalizations l10n, {
  bool keepItemsTogether = false,
}) => totals
    .map((a) {
      final label = a.label(l10n);
      return keepItemsTogether ? label.replaceAll(' ', '\u00a0') : label;
    })
    .join(' · ');

extension ExchangeAllocationLabel on ExchangeAllocation {
  /// "2 Protein" / "2 بروتين".
  String label(AppLocalizations l10n) =>
      l10n.coreExchangeAllocation(Format.num(count), group.label(l10n));
}

extension ExchangeFoodSummary on ExchangeFood {
  /// Short "2 Protein · 1 Starch" summary for a list row.
  String summary(AppLocalizations l10n) => allocations.isEmpty
      ? l10n.coreExchangeNone
      : allocations.map((a) => a.label(l10n)).join(' · ');
}

extension PdfThemeLabel on PdfTheme {
  String label(AppLocalizations l10n) => switch (id) {
    'terracotta' => l10n.corePdfThemeTerracotta,
    'amber' => l10n.corePdfThemeAmber,
    'berry' => l10n.corePdfThemeBerry,
    'graphite' => l10n.corePdfThemeGraphite,
    'emerald' => l10n.corePdfThemeEmerald,
    'ocean' => l10n.corePdfThemeOcean,
    'sunset' => l10n.corePdfThemeSunset,
    'orchid' => l10n.corePdfThemeOrchid,
    'rose' => l10n.corePdfThemeRose,
    'gold' => l10n.corePdfThemeGold,
    'sand' => l10n.corePdfThemeSand,
    'charcoal' => l10n.corePdfThemeCharcoal,
    _ => l10n.corePdfThemeNutriflow,
  };
}

extension DayMealNameLabel on DayMealName {
  /// The block's own title, or its type — numbered when the day holds
  /// several unnamed blocks of that type ("Snack 2").
  String label(AppLocalizations l10n) {
    if (title case final t?) return t;
    final name = type.label(l10n);
    return switch (ordinal) {
      final n? => l10n.coreMealNumbered(name, n),
      null => name,
    };
  }
}

/// What each block is called on screen and in the PDF, by block id: its
/// own name, or its type — numbered when the day has several unnamed of
/// that type ("Snack 2").
Map<String, String> dayMealLabels(
  List<DayMeal> blocks,
  AppLocalizations l10n,
) => {
  for (final MapEntry(:key, :value) in dayMealNames(blocks).entries)
    key: value.label(l10n),
};
