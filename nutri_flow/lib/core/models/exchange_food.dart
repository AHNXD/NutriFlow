import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/core/text/format.dart';

/// One line of an [ExchangeFood]'s worth: this food counts as [count]
/// exchanges of [group].
class ExchangeAllocation {
  const ExchangeAllocation({required this.group, required this.count});

  /// One element of the jsonb list. Public foods are written by other
  /// dietitians' clients, so a value of the wrong type reads as the
  /// fallback (an unknown group as starch, a count that is not a number
  /// as none) instead of failing every search the food appears in.
  factory ExchangeAllocation.fromMap(Map<String, dynamic> map) =>
      ExchangeAllocation(
        group: ExchangeGroup.fromValue(switch (map['group']) {
          final String value => value,
          _ => ExchangeGroup.starch.value,
        }),
        count: switch (map['count']) {
          final num n => n.toDouble(),
          final String s => double.tryParse(s.trim()) ?? 0,
          _ => 0,
        },
      );

  final ExchangeGroup group;
  final double count;

  Map<String, dynamic> toMap() => {'group': group.value, 'count': count};

  /// The jsonb list as stored. Anything that is not a list of objects
  /// reads as no exchanges rather than failing the whole fetch.
  static List<ExchangeAllocation> listFromJson(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final e in raw)
        if (e is Map) ExchangeAllocation.fromMap(Map<String, dynamic>.from(e)),
    ];
  }

  static List<Map<String, dynamic>> listToJson(List<ExchangeAllocation> list) =>
      list.map((e) => e.toMap()).toList();
}

/// Who sees a food: everyone (with the owner's name) or its owner only.
enum FoodVisibility {
  public,
  private;

  static FoodVisibility parse(String? v) =>
      v == 'public' ? FoodVisibility.public : FoodVisibility.private;
}

/// A food in the exchange bank, priced in exchanges rather than in grams
/// of macros — two eggs are "2 protein exchanges".
///
/// [allocations] is a list, not a single group and count, because real
/// foods span groups: a slice of pizza is starch *and* protein *and* fat,
/// and collapsing that to one group would misprice every plan it enters.
class ExchangeFood {
  const ExchangeFood({
    required this.id,
    required this.name,
    this.householdMeasure,
    this.grams,
    this.allocations = const [],
    this.notes,
    this.createdAt,
    this.visibility = FoodVisibility.private,
    this.ownerId,
    this.ownerName,
    this.isMine = true,
    this.sourceFoodId,
    this.savedCopyId,
    this.hidden = false,
  });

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
    visibility: FoodVisibility.parse(map['visibility'] as String?),
    ownerId: map['owner_id'] as String?,
    ownerName: map['owner_name'] as String?,
    isMine: map['is_mine'] as bool? ?? true,
    sourceFoodId: map['source_food_id'] as String?,
    savedCopyId: map['saved_copy_id'] as String?,
    hidden: map['hidden'] as bool? ?? false,
  );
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

  final FoodVisibility visibility;

  /// Null on foods read before accounts (and in tests).
  final String? ownerId;

  /// Shown on public foods.
  final String? ownerName;

  /// The caller owns it (editable). Foods from the "my bank" list are.
  final bool isMine;

  /// The public food this is a saved copy of.
  final String? sourceFoodId;

  /// The caller's saved copy of this public food, if any.
  final String? savedCopyId;

  /// Hidden by an admin: out of everyone's search but its owner's.
  final bool hidden;

  bool get isSaved => savedCopyId != null;

  /// Macros this entry contributes, summed over its groups.
  ///
  /// Milk and meat fat levels are a property of the *plan*, not of the
  /// bank entry, so the caller passes the levels it is working in.
  MacroGrams macros({
    MilkFat milkFat = MilkFat.skim,
    MeatFat meatFat = MeatFat.lean,
  }) {
    var carb = 0.0;
    var protein = 0.0;
    var fat = 0.0;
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
            .map((a) => '${Format.num(a.count)} ${a.group.labelAr}')
            .join(' · ');

  Map<String, dynamic> toInsertMap() => {
    'name': name,
    'household_measure': householdMeasure,
    'grams': grams,
    'exchanges': ExchangeAllocation.listToJson(allocations),
    'notes': notes,
    'visibility': visibility.name,
  };

  ExchangeFood copyWith({
    String? name,
    String? householdMeasure,
    double? grams,
    List<ExchangeAllocation>? allocations,
    String? notes,
    FoodVisibility? visibility,
    String? Function()? savedCopyId,
  }) => ExchangeFood(
    id: id,
    name: name ?? this.name,
    householdMeasure: householdMeasure ?? this.householdMeasure,
    grams: grams ?? this.grams,
    allocations: allocations ?? this.allocations,
    notes: notes ?? this.notes,
    createdAt: createdAt,
    visibility: visibility ?? this.visibility,
    ownerId: ownerId,
    ownerName: ownerName,
    isMine: isMine,
    sourceFoodId: sourceFoodId,
    savedCopyId: savedCopyId == null ? this.savedCopyId : savedCopyId(),
    hidden: hidden,
  );
}
