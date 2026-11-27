/// The catalog of typed measurements a visit can record: one value per
/// column of `patient_measurements`. The ranges are the database's own
/// checks (`patient_measurements_<column>_range`), so the sheet refuses
/// exactly what the database would; `test/core/models/measurement_kind_test.dart`
/// reads the migrations and fails when the two differ. The PDF mirrors this
/// table in `NutriFlow-backend/app/body_metrics.py`.
///
/// Calculated values (BMI, waist-to-hip ratio) are not kinds: they are
/// never stored, see `lib/core/nutrition/body_metrics.dart`.
library;

/// The sheet's sections, in their order.
enum MeasurementGroup { basic, circumferences, composition, other }

/// What a value is counted in. The words are the app's (`app_labels.dart`);
/// [none] is a plain level with no unit (the visceral fat rating).
enum MeasurementUnit { kg, cm, percent, kcalPerDay, mmHg, bpm, none }

enum MeasurementKind {
  weight('weight_kg', MeasurementGroup.basic, MeasurementUnit.kg, 1, 1, 500),
  height('height_cm', MeasurementGroup.basic, MeasurementUnit.cm, 1, 40, 260),
  targetWeight(
    'target_weight_kg',
    MeasurementGroup.basic,
    MeasurementUnit.kg,
    1,
    1,
    500,
  ),
  waist(
    'waist_cm',
    MeasurementGroup.circumferences,
    MeasurementUnit.cm,
    1,
    20,
    300,
  ),
  hip(
    'hip_cm',
    MeasurementGroup.circumferences,
    MeasurementUnit.cm,
    1,
    30,
    300,
  ),
  neck(
    'neck_cm',
    MeasurementGroup.circumferences,
    MeasurementUnit.cm,
    1,
    15,
    80,
  ),
  chest(
    'chest_cm',
    MeasurementGroup.circumferences,
    MeasurementUnit.cm,
    1,
    30,
    250,
  ),
  arm('arm_cm', MeasurementGroup.circumferences, MeasurementUnit.cm, 1, 8, 80),
  thigh(
    'thigh_cm',
    MeasurementGroup.circumferences,
    MeasurementUnit.cm,
    1,
    15,
    150,
  ),
  calf(
    'calf_cm',
    MeasurementGroup.circumferences,
    MeasurementUnit.cm,
    1,
    10,
    80,
  ),
  bodyFat(
    'body_fat_pct',
    MeasurementGroup.composition,
    MeasurementUnit.percent,
    1,
    1,
    80,
  ),
  fatMass(
    'fat_mass_kg',
    MeasurementGroup.composition,
    MeasurementUnit.kg,
    1,
    0.5,
    300,
  ),
  muscleMass(
    'muscle_mass_kg',
    MeasurementGroup.composition,
    MeasurementUnit.kg,
    1,
    1,
    200,
  ),
  bodyWater(
    'body_water_pct',
    MeasurementGroup.composition,
    MeasurementUnit.percent,
    1,
    20,
    85,
  ),
  boneMass(
    'bone_mass_kg',
    MeasurementGroup.composition,
    MeasurementUnit.kg,
    1,
    0.2,
    10,
  ),
  visceralFat(
    'visceral_fat_level',
    MeasurementGroup.composition,
    MeasurementUnit.none,
    0,
    1,
    59,
  ),
  bmr(
    'bmr_kcal',
    MeasurementGroup.composition,
    MeasurementUnit.kcalPerDay,
    0,
    300,
    5000,
  ),
  systolic(
    'systolic_mmhg',
    MeasurementGroup.other,
    MeasurementUnit.mmHg,
    0,
    50,
    260,
  ),
  diastolic(
    'diastolic_mmhg',
    MeasurementGroup.other,
    MeasurementUnit.mmHg,
    0,
    30,
    160,
  ),
  restingHr(
    'resting_hr_bpm',
    MeasurementGroup.other,
    MeasurementUnit.bpm,
    0,
    25,
    250,
  );

  const MeasurementKind(
    this.column,
    this.group,
    this.unit,
    this.decimals,
    this.min,
    this.max,
  );

  /// The `patient_measurements` column holding it.
  final String column;
  final MeasurementGroup group;
  final MeasurementUnit unit;

  /// Decimal places a value may carry (the column's scale).
  final int decimals;

  /// The inclusive range the database accepts.
  final double min;
  final double max;

  /// Every kind of [group], in catalog order.
  static List<MeasurementKind> of(MeasurementGroup group) => [
    for (final k in values)
      if (k.group == group) k,
  ];

  static MeasurementKind? byColumn(String column) =>
      values.where((k) => k.column == column).firstOrNull;
}
