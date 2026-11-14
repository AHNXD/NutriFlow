import 'meal_food_item.dart';
import 'plan_meal.dart';

class PlanDay {
  final String id;
  final String planId;
  final int dayNumber;
  final String? motivationalText;
  final List<PlanMeal> meals;

  /// Foods from the banks placed in this day's meals.
  final List<MealFoodItem> foods;

  const PlanDay({
    required this.id,
    required this.planId,
    required this.dayNumber,
    this.motivationalText,
    this.meals = const [],
    this.foods = const [],
  });

  factory PlanDay.fromMap(
    Map<String, dynamic> map, {
    List<PlanMeal> meals = const [],
    List<MealFoodItem> foods = const [],
  }) => PlanDay(
    id: map['id'] as String,
    planId: map['plan_id'] as String,
    dayNumber: (map['day_number'] as num?)?.toInt() ?? 1,
    motivationalText: map['motivational_text'] as String?,
    meals: meals,
    foods: foods,
  );

  bool get isEmpty => meals.isEmpty && foods.isEmpty;

  PlanDay copyWith({
    List<PlanMeal>? meals,
    List<MealFoodItem>? foods,
    String? Function()? motivationalText,
  }) => PlanDay(
    id: id,
    planId: planId,
    dayNumber: dayNumber,
    motivationalText: motivationalText == null
        ? this.motivationalText
        : motivationalText(),
    meals: meals ?? this.meals,
    foods: foods ?? this.foods,
  );

  Map<String, dynamic> toInsertMap() => {
    'plan_id': planId,
    'day_number': dayNumber,
    'motivational_text': motivationalText,
  };
}
