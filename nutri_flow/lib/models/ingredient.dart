/// A recipe an ingredient is itself made of — a sauce, a dressing, a spice
/// mix. Stored inline under the ingredient's `sub` key.
///
/// Deliberately only one level deep: a sub-recipe's own ingredients never
/// carry another [SubRecipe]. Real recipes don't need it, and allowing it
/// would make both the editor and the PDF card unbounded in height.
class SubRecipe {
  final List<Ingredient> ingredients;
  final List<String> steps;

  const SubRecipe({this.ingredients = const [], this.steps = const []});

  bool get isEmpty => ingredients.isEmpty && steps.isEmpty;
  bool get isNotEmpty => !isEmpty;

  factory SubRecipe.fromMap(Map<String, dynamic> map) => SubRecipe(
    // Flattened on the way in, which is what enforces the single level.
    ingredients: Ingredient.listFromJson(
      map['ingredients'],
    ).map((i) => i.copyWith(clearSub: true)).toList(),
    steps:
        (map['steps'] as List?)?.map((e) => e.toString()).toList() ?? const [],
  );

  Map<String, dynamic> toMap() => {
    'ingredients': Ingredient.listToJson(ingredients),
    'steps': steps,
  };
}

/// One line item of a recipe/drink ingredient list, stored as jsonb:
/// `{ "item": "زبادي يوناني", "amount": "300", "unit": "غ" }`
///
/// An ingredient that needs preparing of its own carries a [sub]:
/// `{ "item": "صوص مايونيز", ..., "sub": { "ingredients": [...], "steps": [...] } }`
/// The column is jsonb, so this needed no migration — rows written before
/// the field existed simply have no `sub` key and parse as null.
class Ingredient {
  final String item;
  final String amount;
  final String unit;
  final SubRecipe? sub;

  const Ingredient({
    required this.item,
    this.amount = '',
    this.unit = '',
    this.sub,
  });

  bool get hasSub => sub != null && sub!.isNotEmpty;

  factory Ingredient.fromMap(Map<String, dynamic> map) {
    final rawSub = map['sub'];
    final parsed = rawSub is Map
        ? SubRecipe.fromMap(Map<String, dynamic>.from(rawSub))
        : null;
    return Ingredient(
      item: map['item'] as String? ?? '',
      amount: map['amount']?.toString() ?? '',
      unit: map['unit'] as String? ?? '',
      sub: (parsed?.isNotEmpty ?? false) ? parsed : null,
    );
  }

  Map<String, dynamic> toMap() => {
    'item': item,
    'amount': amount,
    'unit': unit,
    // Omitted entirely when absent, so rows stay as small as before.
    if (hasSub) 'sub': sub!.toMap(),
  };

  Ingredient copyWith({
    String? item,
    String? amount,
    String? unit,
    SubRecipe? sub,
    bool clearSub = false,
  }) => Ingredient(
    item: item ?? this.item,
    amount: amount ?? this.amount,
    unit: unit ?? this.unit,
    sub: clearSub ? null : (sub ?? this.sub),
  );

  static List<Ingredient> listFromJson(dynamic raw) {
    if (raw == null) return [];
    return (raw as List)
        .map((e) => Ingredient.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static List<Map<String, dynamic>> listToJson(List<Ingredient> list) =>
      list.map((e) => e.toMap()).toList();
}
