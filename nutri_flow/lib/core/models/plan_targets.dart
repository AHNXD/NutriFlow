/// Daily targets carried from the calculator into a new plan's columns.
class PlanTargets {
  const PlanTargets({required this.kcal, this.proteinG, this.carbG, this.fatG});

  final int kcal;
  final int? proteinG;
  final int? carbG;
  final int? fatG;
}
