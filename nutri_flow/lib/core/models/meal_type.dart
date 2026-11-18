/// Meal types used by `recipes.meal_type` and `plan_meals.meal_type`.
/// Recipes additionally allow `drink`, which plan meals do not (drinks live
/// in `helper_drinks` / `plan_drinks` instead — see schema.sql).
enum MealType {
  breakfast('breakfast'),
  lunch('lunch'),
  dinner('dinner'),
  salad('salad'),
  snack('snack'),
  drink('drink');

  const MealType(this.value);

  final String value;

  static MealType fromValue(String value) => MealType.values.firstWhere(
    (e) => e.value == value,
    orElse: () => MealType.snack,
  );

  /// Meal types valid for `plan_meals` (excludes `drink`).
  static const List<MealType> planMealTypes = [
    MealType.breakfast,
    MealType.lunch,
    MealType.dinner,
    MealType.salad,
    MealType.snack,
  ];
}
