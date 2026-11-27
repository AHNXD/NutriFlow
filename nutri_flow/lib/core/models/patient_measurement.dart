import 'package:nutri_flow/core/models/measurement_kind.dart';

/// One dated visit's measurements (table `patient_measurements`,
/// migration 20261114130000_patient_measurements, widened by item 7's
/// migration). Every value is optional, but a saved entry holds at least
/// one measured value: a typed one ([values]) or a custom one
/// ([customValues]). Notes alone are not a measurement.
class PatientMeasurement {
  const PatientMeasurement({
    required this.id,
    required this.patientId,
    required this.measuredOn,
    this.values = const {},
    this.customValues = const {},
    this.notes,
    this.createdAt,
  });

  factory PatientMeasurement.fromMap(Map<String, dynamic> map) {
    final custom = map['custom_values'];
    return PatientMeasurement(
      id: map['id'] as String,
      patientId: map['patient_id'] as String,
      measuredOn: DateTime.parse(map['measured_on'] as String),
      values: {
        for (final k in MeasurementKind.values)
          if (map[k.column] case final num v) k: v.toDouble(),
      },
      customValues: {
        if (custom is Map)
          for (final e in custom.entries)
            if (e.key is String && e.value is num)
              e.key as String: (e.value as num).toDouble(),
      },
      notes: map['notes'] as String?,
      createdAt: map['created_at'] == null
          ? null
          : DateTime.tryParse(map['created_at'] as String),
    );
  }

  final String id;
  final String patientId;
  final DateTime measuredOn;

  /// The typed values recorded at this visit; a kind not here was not
  /// measured.
  final Map<MeasurementKind, double> values;

  /// Custom values by `measurement_fields.id`.
  final Map<String, double> customValues;
  final String? notes;

  /// When the row was written: orders several entries of one day.
  final DateTime? createdAt;

  double? value(MeasurementKind kind) => values[kind];

  double? get weightKg => values[MeasurementKind.weight];
  double? get heightCm => values[MeasurementKind.height];
  double? get targetWeightKg => values[MeasurementKind.targetWeight];
  double? get waistCm => values[MeasurementKind.waist];
  double? get hipCm => values[MeasurementKind.hip];
  double? get bodyFatPct => values[MeasurementKind.bodyFat];

  /// At least one measured value (notes do not count).
  bool get hasValue => values.isNotEmpty || customValues.isNotEmpty;

  /// Oldest first: by day, then by when it was written, then by id, the
  /// order the PDF uses too.
  static int compare(PatientMeasurement a, PatientMeasurement b) {
    final byDay = a.measuredOn.compareTo(b.measuredOn);
    if (byDay != 0) return byDay;
    final ca = a.createdAt;
    final cb = b.createdAt;
    if (ca != null && cb != null && ca != cb) return ca.compareTo(cb);
    if (ca == null && cb != null) return -1;
    if (ca != null && cb == null) return 1;
    return a.id.compareTo(b.id);
  }

  PatientMeasurement copyWith({
    String? id,
    String? patientId,
    DateTime? measuredOn,
    Map<MeasurementKind, double>? values,
    Map<String, double>? customValues,
    String? notes,
    bool clearNotes = false,
    DateTime? createdAt,
  }) => PatientMeasurement(
    id: id ?? this.id,
    patientId: patientId ?? this.patientId,
    measuredOn: measuredOn ?? this.measuredOn,
    values: values ?? this.values,
    customValues: customValues ?? this.customValues,
    notes: clearNotes ? null : notes ?? this.notes,
    createdAt: createdAt ?? this.createdAt,
  );

  String get _day =>
      '${measuredOn.year.toString().padLeft(4, '0')}-'
      '${measuredOn.month.toString().padLeft(2, '0')}-'
      '${measuredOn.day.toString().padLeft(2, '0')}';

  /// A new entry. Only the measured columns are sent, so an entry with the
  /// first three values still saves on a database before item 7's columns.
  Map<String, dynamic> toInsertMap() => {
    'patient_id': patientId,
    'measured_on': _day,
    for (final e in values.entries) e.key.column: e.value,
    if (customValues.isNotEmpty) 'custom_values': customValues,
    'notes': notes,
  };

  /// An edit: every column, so a value cleared in the sheet is cleared in
  /// the row.
  Map<String, dynamic> toUpdateMap() => {
    'measured_on': _day,
    for (final k in MeasurementKind.values) k.column: values[k],
    'custom_values': customValues,
    'notes': notes,
  };

  /// Undo of a delete: the same row again, same id and write time, so it
  /// takes its old place in the history.
  Map<String, dynamic> toRestoreMap() => {
    'id': id,
    ...toInsertMap(),
    'created_at': ?createdAt?.toUtc().toIso8601String(),
  };
}
