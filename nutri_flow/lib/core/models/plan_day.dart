import 'package:nutri_flow/core/models/day_meal.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/plan_meal.dart';

class PlanDay {
  final String id;
  final String planId;
  final int dayNumber;
  final String? motivationalText;
  final List<PlanMeal> meals;

  /// Foods from the banks placed in this day's meals.
  final List<MealFoodItem> foods;

  /// The day's meals in order (empty before the day_meals migration).
  final List<DayMeal> blocks;

  const PlanDay({
    required this.id,
    required this.planId,
    required this.dayNumber,
    this.motivationalText,
    this.meals = const [],
    this.foods = const [],
    this.blocks = const [],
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
    List<DayMeal>? blocks,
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
    blocks: blocks ?? this.blocks,
  );

  /// Blocks in order.
  List<DayMeal> get orderedBlocks =>
      [...blocks]..sort((a, b) => a.position.compareTo(b.position));

  Map<String, dynamic> toInsertMap() => {
    'plan_id': planId,
    'day_number': dayNumber,
    'motivational_text': motivationalText,
  };
}
