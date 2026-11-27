/// A dietitian's own measurement (table `measurement_fields`, item 7's
/// migration): anything the catalog does not hold, recorded per visit in
/// `patient_measurements.custom_values` under the field's id. Fields are
/// archived, never deleted, so a visit keeps its label and unit.
class MeasurementField {
  const MeasurementField({
    required this.id,
    required this.label,
    this.unit = '',
    this.decimals = 1,
    this.minValue,
    this.maxValue,
    this.sortOrder = 0,
    this.archived = false,
    this.createdAt,
  });

  factory MeasurementField.fromMap(Map<String, dynamic> map) =>
      MeasurementField(
        id: map['id'] as String,
        label: map['label'] as String? ?? '',
        unit: map['unit'] as String? ?? '',
        decimals: (map['decimals'] as num?)?.toInt() ?? 1,
        minValue: (map['min_value'] as num?)?.toDouble(),
        maxValue: (map['max_value'] as num?)?.toDouble(),
        sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
        archived: map['archived'] as bool? ?? false,
        createdAt: map['created_at'] == null
            ? null
            : DateTime.tryParse(map['created_at'] as String),
      );

  /// The database's limits (measurement_fields checks).
  static const maxLabel = 40;
  static const maxUnit = 12;
  static const maxDecimals = 2;

  /// Fields a dietitian may have in use: archived ones do not count, so
  /// archiving one makes room (measurement_fields active cap).
  static const maxActive = 40;

  /// Fields a dietitian may keep in all, archived ones included (the
  /// database's backstop).
  static const maxKept = 200;

  final String id;
  final String label;

  /// Free text, may be empty.
  final String unit;
  final int decimals;
  final double? minValue;
  final double? maxValue;
  final int sortOrder;

  /// Hidden from new entries; past values keep showing.
  final bool archived;
  final DateTime? createdAt;

  /// By order, then by when added: how lists and the sheet show them.
  static int compare(MeasurementField a, MeasurementField b) {
    final byOrder = a.sortOrder.compareTo(b.sortOrder);
    if (byOrder != 0) return byOrder;
    final ca = a.createdAt;
    final cb = b.createdAt;
    if (ca != null && cb != null && ca != cb) return ca.compareTo(cb);
    return a.id.compareTo(b.id);
  }

  /// The trimmed, case-folded label: two live fields may not share it.
  String get labelKey => label.trim().toLowerCase();

  MeasurementField copyWith({
    String? label,
    String? unit,
    int? decimals,
    double? minValue,
    double? maxValue,
    bool clearMin = false,
    bool clearMax = false,
    int? sortOrder,
    bool? archived,
  }) => MeasurementField(
    id: id,
    label: label ?? this.label,
    unit: unit ?? this.unit,
    decimals: decimals ?? this.decimals,
    minValue: clearMin ? null : minValue ?? this.minValue,
    maxValue: clearMax ? null : maxValue ?? this.maxValue,
    sortOrder: sortOrder ?? this.sortOrder,
    archived: archived ?? this.archived,
    createdAt: createdAt,
  );

  /// The owner is the caller (the column's default), never sent.
  Map<String, dynamic> toInsertMap() => {
    'label': label.trim(),
    'unit': unit.trim(),
    'decimals': decimals,
    'min_value': minValue,
    'max_value': maxValue,
    'sort_order': sortOrder,
    'archived': archived,
  };
}
