/// How a plan's meals are written: the default kind of item the builder
/// adds and how the PDF lays out a day (`plans.plan_style`, migration
/// 20261120110000_plan_style).
///
/// A style never limits what a plan may hold: every plan can carry dishes
/// and portions side by side. It only picks the default.
enum PlanStyle {
  /// Dishes: recipes from the bank or written by hand. The PDF prints
  /// meal cards, as every plan did before styles existed.
  recipes('recipes'),

  /// Exchange portions: a count of a food group ("2 starch") or a
  /// specific bank food. The PDF prints portion lines and exchange totals.
  portions('portions'),

  /// Dishes and portions together, in the order they were added.
  mixed('mixed');

  const PlanStyle(this.value);

  /// Stored form. Kept apart from any label so renaming one never
  /// orphans saved rows.
  final String value;

  /// The style stored as [value]; anything unknown (or missing, on a row
  /// read before the migration) is [recipes], which is how those plans
  /// have always printed.
  static PlanStyle fromValue(String? value) => PlanStyle.values.firstWhere(
    (e) => e.value == value,
    orElse: () => PlanStyle.recipes,
  );

  /// Whether a meal block lists its dishes and portions in one shared
  /// order (portions and mixed) rather than dishes first, then portions
  /// (recipes, as the PDF prints them).
  bool get mergesItems => this != PlanStyle.recipes;
}
