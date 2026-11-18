import 'package:nutri_flow/core/nutrition/calc_text.dart';
import 'package:nutri_flow/core/nutrition/energy_calculator.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/core/nutrition/nutrition_math.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';

/// The calculators' shown working in the app's language.
///
/// Pass one to `EnergyCalculator`, `MacroGrams.fromSplit` and
/// `ExchangeSolver.solve`:
///
///     EnergyCalculator.estimate(text: AppCalcText(l10n), ...)
class AppCalcText implements CalcText {
  const AppCalcText(this.l10n);

  final AppLocalizations l10n;

  @override
  String get unitKcal => l10n.unitKcal;
  @override
  String get unitGrams => l10n.unitGrams;
  @override
  String get unitExchange => l10n.coreCalcUnitExchange;
  @override
  String get unitMegajoulesPerDay => l10n.coreCalcUnitMjPerDay;
  @override
  String get unitBmi => l10n.coreCalcUnitBmi;
  @override
  String percent(String value) => l10n.coreCalcPercent(value);

  @override
  String get bmiLabel => l10n.coreCalcBmiLabel;

  @override
  String get mifflinRestingLabel => l10n.coreCalcMifflinResting;
  @override
  String mifflinBasis(String factor, ActivityLevel activity) =>
      l10n.coreCalcMifflinBasis(factor, activity.label(l10n));
  @override
  String get bmrLabel => l10n.coreCalcBmrLabel;
  @override
  String mifflinSexNote(String signedTerm, Sex sex) =>
      l10n.coreCalcMifflinSexNote(signedTerm, sex.label(l10n));
  @override
  String get tdeeLabel => l10n.coreCalcTdeeLabel;
  @override
  String activityFactorNote(ActivityLevel activity) =>
      l10n.coreCalcActivityFactorNote(activity.label(l10n));

  @override
  String get under3Basis => l10n.coreCalcUnder3Basis;
  @override
  String get equationChoiceLabel => l10n.coreCalcEquationChoice;
  @override
  String get under3Expression => l10n.coreCalcUnder3Expression;
  @override
  String get under3Note => l10n.coreCalcUnder3Note;

  @override
  String henryRestingLabel(HenryAgeBand band) =>
      l10n.coreCalcHenryResting(band.label(l10n));
  @override
  String henryBasis(HenryAgeBand band, String factor) =>
      l10n.coreCalcHenryBasis(band.label(l10n), factor);
  @override
  String get henryMegajoulesLabel => l10n.coreCalcHenryMjLabel;
  @override
  String get henryHeightNote => l10n.coreCalcHenryHeightNote;
  @override
  String henrySource(HenryAgeBand band, Sex sex) =>
      l10n.coreCalcHenrySource(band.label(l10n), sex.label(l10n));
  @override
  String get toKcalLabel => l10n.coreCalcToKcalLabel;
  @override
  String get henryKcalNote => l10n.coreCalcHenryKcalNote;
  @override
  String get maintenanceLabel => l10n.coreCalcMaintenanceLabel;

  @override
  String eerBasis(ChildActivity activity, String pa) =>
      l10n.coreCalcEerBasis(activity.label(l10n), pa);
  @override
  String get eerAgeTermLabel => l10n.coreCalcEerAgeTermLabel;
  @override
  String eerSource({required bool boys, required bool youngerBand}) =>
      switch ((boys, youngerBand)) {
        (true, true) => l10n.coreCalcEerSourceBoysYounger,
        (true, false) => l10n.coreCalcEerSourceBoysOlder,
        (false, true) => l10n.coreCalcEerSourceGirlsYounger,
        (false, false) => l10n.coreCalcEerSourceGirlsOlder,
      };
  @override
  String get eerBodyTermLabel => l10n.coreCalcEerBodyTermLabel;
  @override
  String get heightInMetresNote => l10n.coreCalcHeightInMetresNote;
  @override
  String get eerPaLabel => l10n.coreCalcEerPaLabel;
  @override
  String get eerPaNote => l10n.coreCalcEerPaNote;
  @override
  String get growthLabel => l10n.coreCalcGrowthLabel;
  @override
  String get growthNote => l10n.coreCalcGrowthNote;
  @override
  String get eerTotalLabel => l10n.coreCalcEerTotalLabel;
  @override
  String get eerTotalNote => l10n.coreCalcEerTotalNote;

  @override
  String get carbsLabel => l10n.macroCarbs;
  @override
  String get proteinLabel => l10n.macroProtein;
  @override
  String get fatLabel => l10n.macroFat;
  @override
  String get atwaterSource => l10n.coreCalcAtwaterSource;

  @override
  String get starchUnitLabel => l10n.coreCalcStarchUnitLabel;
  @override
  String starchUnitNote({
    required String carb,
    required String protein,
    required String fat,
  }) => l10n.coreCalcStarchUnitNote(carb, protein, fat);
  @override
  String get starchUnitSource => l10n.coreCalcStarchUnitSource;
  @override
  String get anchorCarbLabel => l10n.coreCalcAnchorCarbLabel;
  @override
  String get anchorCarbNote => l10n.coreCalcAnchorCarbNote;
  @override
  String get carbLeftLabel => l10n.coreCalcCarbLeftLabel;
  @override
  String get starchCountLabel => l10n.coreCalcStarchCountLabel;
  @override
  String get carbGroupProteinLabel => l10n.coreCalcCarbGroupProteinLabel;
  @override
  String get carbGroupProteinNote => l10n.coreCalcCarbGroupProteinNote;
  @override
  String get proteinLeftLabel => l10n.coreCalcProteinLeftLabel;
  @override
  String get meatCountLabel => l10n.coreCalcMeatCountLabel;
  @override
  String get otherFatLabel => l10n.coreCalcOtherFatLabel;
  @override
  String otherFatNote(MilkFat milkFat, MeatFat meatFat) =>
      l10n.coreCalcOtherFatNote(milkFat.label(l10n), meatFat.label(l10n));
  @override
  String get fatLeftLabel => l10n.coreCalcFatLeftLabel;
  @override
  String get fatCountLabel => l10n.coreCalcFatCountLabel;
  @override
  String get achievedLabel => l10n.coreCalcAchievedLabel;
  @override
  String achievedExpression({
    required String carb,
    required String protein,
    required String fat,
  }) => l10n.coreCalcAchievedExpression(carb, protein, fat);
  @override
  String achievedNote({
    required String carb,
    required String protein,
    required String fat,
  }) => l10n.coreCalcAchievedNote(carb, protein, fat);
  @override
  String clampedNote(String value) => l10n.coreCalcClampedNote(value);
  @override
  String roundedNote({required String exact, required String step}) =>
      l10n.coreCalcRoundedNote(exact, step);
}
