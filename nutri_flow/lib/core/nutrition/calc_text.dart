/// The words of the shown working, supplied by the caller.
///
/// The calculators in this folder emit their own [CalcStep]s — the numbers
/// and expressions are computed where the arithmetic happens — but core is
/// pure Dart and holds no display text. Every label, note, unit and source
/// line a step carries comes from this interface instead, so the working
/// reads in the app's language without the arithmetic being re-derived
/// next to it.
///
/// Arguments that are numbers arrive already formatted the way the
/// expressions format them (`CalcStep.n` / `CalcStep.signed`), so the
/// words around them never re-round a value.
library;

import 'package:nutri_flow/core/nutrition/calc_step.dart';
import 'package:nutri_flow/core/nutrition/energy_calculator.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/core/nutrition/nutrition_math.dart';

abstract interface class CalcText {
  // Units.

  /// Kilocalories, after a number.
  String get unitKcal;

  /// Grams, after a number.
  String get unitGrams;

  /// One exchange (portion), after a count.
  String get unitExchange;

  /// Megajoules a day, after a number.
  String get unitMegajoulesPerDay;

  /// kg/m², after a BMI.
  String get unitBmi;

  /// [value] followed by a percent sign, inside an expression.
  String percent(String value);

  // BMI.

  String get bmiLabel;

  // Energy: Mifflin-St Jeor.

  /// Name of the resting figure under Mifflin-St Jeor.
  String get mifflinRestingLabel;

  /// How the total was reached under Mifflin-St Jeor.
  String mifflinBasis(String factor, ActivityLevel activity);

  String get bmrLabel;

  /// The sex term's note: [signedTerm] is e.g. "+ 5" or "− 161".
  String mifflinSexNote(String signedTerm, Sex sex);

  String get tdeeLabel;

  /// "Activity factor: [activity]".
  String activityFactorNote(ActivityLevel activity);

  // Energy: under 3 on the American path.

  String get under3Basis;
  String get equationChoiceLabel;
  String get under3Expression;
  String get under3Note;

  // Energy: Henry (Oxford).

  /// Name of the resting figure under Henry for [band].
  String henryRestingLabel(HenryAgeBand band);

  /// How the total was reached under Henry.
  String henryBasis(HenryAgeBand band, String factor);

  String get henryMegajoulesLabel;
  String get henryHeightNote;

  /// Where the Henry coefficients come from, for [band] and [sex].
  String henrySource(HenryAgeBand band, Sex sex);

  String get toKcalLabel;
  String get henryKcalNote;
  String get maintenanceLabel;

  // Energy: IOM EER (children).

  /// How the total was reached under IOM EER; [pa] is the PA coefficient.
  String eerBasis(ChildActivity activity, String pa);

  String get eerAgeTermLabel;

  /// Where the EER equation comes from: boys or girls, 3–8 or 9–18 years.
  String eerSource({required bool boys, required bool youngerBand});

  String get eerBodyTermLabel;
  String get heightInMetresNote;
  String get eerPaLabel;
  String get eerPaNote;
  String get growthLabel;
  String get growthNote;
  String get eerTotalLabel;
  String get eerTotalNote;

  // Macro grams.

  String get carbsLabel;
  String get proteinLabel;
  String get fatLabel;
  String get atwaterSource;

  // Exchange solve.

  String get starchUnitLabel;

  /// One portion of the custom starch unit, in grams per macro.
  String starchUnitNote({
    required String carb,
    required String protein,
    required String fat,
  });

  String get starchUnitSource;
  String get anchorCarbLabel;
  String get anchorCarbNote;
  String get carbLeftLabel;
  String get starchCountLabel;
  String get carbGroupProteinLabel;
  String get carbGroupProteinNote;
  String get proteinLeftLabel;
  String get meatCountLabel;
  String get otherFatLabel;

  /// The fat levels the plan works in.
  String otherFatNote(MilkFat milkFat, MeatFat meatFat);

  String get fatLeftLabel;
  String get fatCountLabel;
  String get achievedLabel;

  /// What the exchanges deliver, in grams per macro.
  String achievedExpression({
    required String carb,
    required String protein,
    required String fat,
  });

  /// The signed difference from the target, in grams per macro.
  String achievedNote({
    required String carb,
    required String protein,
    required String fat,
  });

  /// A remainder that came out negative ([value]) and was clamped at zero.
  String clampedNote(String value);

  /// An exact count ([exact]) rounded to the nearest [step].
  String roundedNote({required String exact, required String step});
}
