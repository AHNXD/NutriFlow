import 'exchange_math.dart';

/// One line of an [ExchangeFood]'s worth: this food counts as [count]
/// exchanges of [group].
class ExchangeAllocation {
  const ExchangeAllocation({required this.group, required this.count});

  final ExchangeGroup group;
  final double count;

  factory ExchangeAllocation.fromMap(Map<String, dynamic> map) =>
      ExchangeAllocation(
        group: ExchangeGroup.fromValue(map['group'] as String? ?? 'starch'),
        count: (map['count'] as num?)?.toDouble() ?? 0,
      );

  Map<String, dynamic> toMap() => {'group': group.value, 'count': count};

  static List<ExchangeAllocation> listFromJson(dynamic raw) {
    if (raw == null) return const [];
    return (raw as List)
        .map(
          (e) =>
              ExchangeAllocation.fromMap(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  static List<Map<String, dynamic>> listToJson(List<ExchangeAllocation> list) =>
      list.map((e) => e.toMap()).toList();
}

/// A food in the exchange bank, priced in exchanges rather than in grams
/// of macros — two eggs are "2 protein exchanges".
///
/// [allocations] is a list, not a single group and count, because real
/// foods span groups: a slice of pizza is starch *and* protein *and* fat,
/// and collapsing that to one group would misprice every plan it enters.
class ExchangeFood {
  final String id;
  final String name;

  /// How the patient measures it — "٢ حبة", "كوب", "رغيف صغير". The
  /// exchange system is a household-measure system; a bank entry without
  /// one is not usable at the table.
  final String? householdMeasure;

  /// Optional weight for the same portion, for dietitians who weigh.
  final double? grams;

  final List<ExchangeAllocation> allocations;
  final String? notes;
  final DateTime? createdAt;

  const ExchangeFood({
    required this.id,
    required this.name,
    this.householdMeasure,
    this.grams,
    this.allocations = const [],
    this.notes,
    this.createdAt,
  });

  /// Macros this entry contributes, summed over its groups.
  ///
  /// Milk and meat fat levels are a property of the *plan*, not of the
  /// bank entry, so the caller passes the levels it is working in.
  MacroGrams macros({
    MilkFat milkFat = MilkFat.skim,
    MeatFat meatFat = MeatFat.lean,
  }) {
    var carb = 0.0, protein = 0.0, fat = 0.0;
    for (final a in allocations) {
      final v = ExchangeSolver.valueOf(
        a.group,
        milkFat: milkFat,
        meatFat: meatFat,
      );
      carb += a.count * v.carbGrams;
      protein += a.count * v.proteinGrams;
      fat += a.count * v.fatGrams;
    }
    return MacroGrams(carb: carb, protein: protein, fat: fat);
  }

  /// Short "٢ بروتين · ١ نشويات" summary for a list row.
  String get summaryAr => allocations.isEmpty
      ? 'بلا حصص'
      : allocations
            .map((a) => '${_fmt(a.count)} ${a.group.labelAr}')
            .join(' · ');

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  factory ExchangeFood.fromMap(Map<String, dynamic> map) => ExchangeFood(
    id: map['id'] as String,
    name: map['name'] as String? ?? '',
    householdMeasure: map['household_measure'] as String?,
    grams: (map['grams'] as num?)?.toDouble(),
    allocations: ExchangeAllocation.listFromJson(map['exchanges']),
    notes: map['notes'] as String?,
    createdAt: map['created_at'] != null
        ? DateTime.tryParse(map['created_at'] as String)
        : null,
  );

  Map<String, dynamic> toInsertMap() => {
    'name': name,
    'household_measure': householdMeasure,
    'grams': grams,
    'exchanges': ExchangeAllocation.listToJson(allocations),
    'notes': notes,
  };

  ExchangeFood copyWith({
    String? name,
    String? householdMeasure,
    double? grams,
    List<ExchangeAllocation>? allocations,
    String? notes,
  }) => ExchangeFood(
    id: id,
    name: name ?? this.name,
    householdMeasure: householdMeasure ?? this.householdMeasure,
    grams: grams ?? this.grams,
    allocations: allocations ?? this.allocations,
    notes: notes ?? this.notes,
    createdAt: createdAt,
  );
}
