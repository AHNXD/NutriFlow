/// A recipe an ingredient is itself made of — a sauce, a dressing, a spice
/// mix. Stored inline under the ingredient's `sub` key.
///
/// Deliberately only one level deep: a sub-recipe's own ingredients never
/// carry another [SubRecipe]. Real recipes don't need it, and allowing it
/// would make both the editor and the PDF card unbounded in height.
class SubRecipe {
  const SubRecipe({this.ingredients = const [], this.steps = const []});

  factory SubRecipe.fromMap(Map<String, dynamic> map) => SubRecipe(
    // Flattened on the way in, which is what enforces the single level.
    ingredients: Ingredient.listFromJson(
      map['ingredients'],
    ).map((i) => i.copyWith(clearSub: true)).toList(),
    steps: [
      if (map['steps'] case final List<Object?> steps)
        for (final e in steps) '$e',
    ],
  );
  final List<Ingredient> ingredients;
  final List<String> steps;

  bool get isEmpty => ingredients.isEmpty && steps.isEmpty;
  bool get isNotEmpty => !isEmpty;

  Map<String, dynamic> toMap() => {
    'ingredients': Ingredient.listToJson(ingredients),
    'steps': steps,
  };
}

/// One line item of a recipe/drink ingredient list, stored as jsonb:
/// `{ "item": "زبادي يوناني", "amount": "300", "unit": "غ" }`
///
/// An ingredient that needs preparing of its own carries a [sub]:
/// `{ "item": "صوص مايونيز", ...,
///   "sub": { "ingredients": [...], "steps": [...] } }`
/// The column is jsonb, so this needed no migration — rows written before
/// the field existed simply have no `sub` key and parse as null.
class Ingredient {
  const Ingredient({
    required this.item,
    this.amount = '',
    this.unit = '',
    this.sub,
  });

  factory Ingredient.fromMap(Map<String, dynamic> map) {
    final rawSub = map['sub'];
    final parsed = rawSub is Map
        ? SubRecipe.fromMap(Map<String, dynamic>.from(rawSub))
        : null;
    return Ingredient(
      item: map['item']?.toString() ?? '',
      amount: map['amount']?.toString() ?? '',
      unit: map['unit']?.toString() ?? '',
      sub: (parsed?.isNotEmpty ?? false) ? parsed : null,
    );
  }
  final String item;
  final String amount;
  final String unit;
  final SubRecipe? sub;

  bool get hasSub => sub?.isNotEmpty ?? false;

  Map<String, dynamic> toMap() => {
    'item': item,
    'amount': amount,
    'unit': unit,
    // Omitted entirely when absent, so rows stay as small as before.
    if (sub case final sub? when sub.isNotEmpty) 'sub': sub.toMap(),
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

  /// The jsonb list as stored. Anything that is not a list of objects (a
  /// hand-edited or legacy row) reads as no ingredients rather than
  /// failing the whole fetch it arrived in.
  static List<Ingredient> listFromJson(Object? raw) {
    if (raw is! List) return [];
    return [
      for (final e in raw)
        if (e is Map) Ingredient.fromMap(Map<String, dynamic>.from(e)),
    ];
  }

  static List<Map<String, dynamic>> listToJson(List<Ingredient> list) =>
      list.map((e) => e.toMap()).toList();
}
