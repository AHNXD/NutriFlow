import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';

/// A food from a bank placed in a plan's meal. It keeps its own copy of
/// the food (name, measure, exchanges and the nutrition worked out when
/// it was added), so a later edit or deletion in any bank never changes
/// a plan already written. [foodId] is only a link back.
class MealFoodItem {
  const MealFoodItem({
    required this.id,
    required this.planDayId,
    required this.mealType,
    required this.name,
    this.sortOrder = 0,
    this.dayMealId,
    this.foodId,
    this.householdMeasure,
    this.grams,
    this.portions = 1,
    this.allocations = const [],
    this.kcal,
    this.proteinG,
    this.carbG,
    this.fatG,
  });

  /// The snapshot of [food] at [portions] portions.
  factory MealFoodItem.fromFood(
    ExchangeFood food, {
    required String planDayId,
    required MealType mealType,
    required double portions,
    int sortOrder = 0,
    String? dayMealId,
  }) {
    final g = food.macros();
    final grams = food.grams;
    return MealFoodItem(
      id: '',
      planDayId: planDayId,
      mealType: mealType,
      sortOrder: sortOrder,
      dayMealId: dayMealId,
      foodId: food.id,
      name: food.name,
      householdMeasure: food.householdMeasure,
      grams: grams == null ? null : grams * portions,
      portions: portions,
      allocations: [
        for (final a in food.allocations)
          ExchangeAllocation(group: a.group, count: a.count * portions),
      ],
      kcal: _round(g.kcal * portions),
      proteinG: _round(g.protein * portions),
      carbG: _round(g.carb * portions),
      fatG: _round(g.fat * portions),
    );
  }

  factory MealFoodItem.fromMap(Map<String, dynamic> m) => MealFoodItem(
    id: m['id'] as String,
    planDayId: m['plan_day_id'] as String,
    mealType: MealType.fromValue(m['meal_type'] as String? ?? 'snack'),
    sortOrder: (m['sort_order'] as num?)?.toInt() ?? 0,
    dayMealId: m['day_meal_id'] as String?,
    foodId: m['food_id'] as String?,
    name: m['name'] as String? ?? '',
    householdMeasure: m['household_measure'] as String?,
    grams: (m['grams'] as num?)?.toDouble(),
    portions: (m['portions'] as num?)?.toDouble() ?? 1,
    allocations: ExchangeAllocation.listFromJson(m['exchanges']),
    kcal: (m['kcal'] as num?)?.toDouble(),
    proteinG: (m['protein_g'] as num?)?.toDouble(),
    carbG: (m['carb_g'] as num?)?.toDouble(),
    fatG: (m['fat_g'] as num?)?.toDouble(),
  );

  final String id;
  final String planDayId;
  final MealType mealType;
  final int sortOrder;

  /// The block of the day it sits in.
  final String? dayMealId;
  final String? foodId;
  final String name;
  final String? householdMeasure;
  final double? grams;
  final double portions;

  /// Exchanges for ALL portions (already multiplied).
  final List<ExchangeAllocation> allocations;
  final double? kcal;
  final double? proteinG;
  final double? carbG;
  final double? fatG;

  static double _round(double v) => (v * 10).roundToDouble() / 10;

  MacroGrams get macros =>
      MacroGrams(carb: carbG ?? 0, protein: proteinG ?? 0, fat: fatG ?? 0);

  Map<String, dynamic> toInsertMap() => {
    'plan_day_id': planDayId,
    'meal_type': mealType.value,
    'sort_order': sortOrder,
    if (dayMealId != null) 'day_meal_id': dayMealId,
    'food_id': foodId,
    'name': name,
    'household_measure': householdMeasure,
    'grams': grams,
    'portions': portions,
    'exchanges': ExchangeAllocation.listToJson(allocations),
    'kcal': kcal,
    'protein_g': proteinG,
    'carb_g': carbG,
    'fat_g': fatG,
  };

  MealFoodItem copyWith({
    String? planDayId,
    String? id,
    String? Function()? dayMealId,
  }) => MealFoodItem(
    id: id ?? this.id,
    planDayId: planDayId ?? this.planDayId,
    mealType: mealType,
    sortOrder: sortOrder,
    dayMealId: dayMealId == null ? this.dayMealId : dayMealId(),
    foodId: foodId,
    name: name,
    householdMeasure: householdMeasure,
    grams: grams,
    portions: portions,
    allocations: allocations,
    kcal: kcal,
    proteinG: proteinG,
    carbG: carbG,
    fatG: fatG,
  );
}
