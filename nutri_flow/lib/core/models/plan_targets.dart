/// Daily targets carried from the calculator into a new plan's columns.
class PlanTargets {
  const PlanTargets({required this.kcal, this.proteinG, this.carbG, this.fatG});

  /// The range the `plans.target_kcal` column accepts
  /// (supabase/migrations/20261114120000_plan_targets.sql).
  static const minKcal = 500;
  static const maxKcal = 10000;

  /// The most each `plans.target_*_g` column accepts, in grams a day.
  static const maxMacroG = 1000;

  final int kcal;
  final int? proteinG;
  final int? carbG;
  final int? fatG;

  /// True when [kcal] is inside the range the plan column accepts.
  bool get kcalFitsPlan => kcal >= minKcal && kcal <= maxKcal;

  /// True when every macro present is inside the range its column accepts.
  bool get macrosFitPlan => [
    proteinG,
    carbG,
    fatG,
  ].every((g) => g == null || (g >= 0 && g <= maxMacroG));

  /// True when a plan can be saved with these targets.
  bool get fitsPlan => kcalFitsPlan && macrosFitPlan;
}
