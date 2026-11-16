/// One dated measurement (table `patient_measurements`, migration
/// 20261114130000_patient_measurements). At least one value is set.
class PatientMeasurement {
  const PatientMeasurement({
    required this.id,
    required this.patientId,
    required this.measuredOn,
    this.weightKg,
    this.waistCm,
    this.bodyFatPct,
    this.notes,
  });

  final String id;
  final String patientId;
  final DateTime measuredOn;
  final double? weightKg;
  final double? waistCm;
  final double? bodyFatPct;
  final String? notes;

  bool get hasValue =>
      weightKg != null || waistCm != null || bodyFatPct != null;

  factory PatientMeasurement.fromMap(Map<String, dynamic> map) =>
      PatientMeasurement(
        id: map['id'] as String,
        patientId: map['patient_id'] as String,
        measuredOn: DateTime.parse(map['measured_on'] as String),
        weightKg: (map['weight_kg'] as num?)?.toDouble(),
        waistCm: (map['waist_cm'] as num?)?.toDouble(),
        bodyFatPct: (map['body_fat_pct'] as num?)?.toDouble(),
        notes: map['notes'] as String?,
      );

  Map<String, dynamic> toInsertMap() => {
    'patient_id': patientId,
    'measured_on':
        '${measuredOn.year.toString().padLeft(4, '0')}-'
        '${measuredOn.month.toString().padLeft(2, '0')}-'
        '${measuredOn.day.toString().padLeft(2, '0')}',
    'weight_kg': weightKg,
    'waist_cm': waistCm,
    'body_fat_pct': bodyFatPct,
    'notes': notes,
  };
}
