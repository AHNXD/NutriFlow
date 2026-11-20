import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';

/// A portion placed in a plan's meal: either a food from a bank, or a
/// count of one exchange group with no food chosen ("2 starch").
///
/// A bank food keeps its own copy of the food (name, measure, exchanges
/// and the nutrition worked out when it was added), so a later edit or
/// deletion in any bank never changes a plan already written. [foodId] is
/// only a link back.
///
/// A group portion has [exchangeGroup] set, no [foodId] and usually no
/// [name]: the app shows the group's label in its own language and the PDF
/// the Arabic one, so the label is never stored. Its [allocations] are
/// `[{group, count: portions}]` like any food's, so every total reads both
/// kinds the same way.
class MealFoodItem {
  const MealFoodItem({
    required this.id,
    required this.planDayId,
    required this.mealType,
    this.name,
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
    this.exchangeGroup,
    this.note,
  });

  /// The snapshot of [food] at [portions] portions.
  factory MealFoodItem.fromFood(
    ExchangeFood food, {
    required String planDayId,
    required MealType mealType,
    required double portions,
    int sortOrder = 0,
    String? dayMealId,
    String? note,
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
      note: note,
    );
  }

  /// [portions] exchanges of [group], with no food chosen. Its nutrition
  /// is the group's published values at skim milk and lean meat, the same
  /// levels [MealFoodItem.fromFood] works in.
  factory MealFoodItem.fromGroup(
    ExchangeGroup group, {
    required String planDayId,
    required MealType mealType,
    required double portions,
    int sortOrder = 0,
    String? dayMealId,
    String? note,
    String id = '',
  }) {
    final v = ExchangeSolver.valueOf(group);
    final g = MacroGrams(
      carb: v.carbGrams * portions,
      protein: v.proteinGrams * portions,
      fat: v.fatGrams * portions,
    );
    return MealFoodItem(
      id: id,
      planDayId: planDayId,
      mealType: mealType,
      sortOrder: sortOrder,
      dayMealId: dayMealId,
      exchangeGroup: group,
      portions: portions,
      allocations: [ExchangeAllocation(group: group, count: portions)],
      kcal: _round(g.kcal),
      proteinG: _round(g.protein),
      carbG: _round(g.carb),
      fatG: _round(g.fat),
      note: note,
    );
  }

  factory MealFoodItem.fromMap(Map<String, dynamic> m) => MealFoodItem(
    id: m['id'] as String,
    planDayId: m['plan_day_id'] as String,
    mealType: MealType.fromValue(m['meal_type'] as String? ?? 'snack'),
    sortOrder: (m['sort_order'] as num?)?.toInt() ?? 0,
    dayMealId: m['day_meal_id'] as String?,
    foodId: m['food_id'] as String?,
    name: m['name'] as String?,
    householdMeasure: m['household_measure'] as String?,
    grams: (m['grams'] as num?)?.toDouble(),
    portions: (m['portions'] as num?)?.toDouble() ?? 1,
    allocations: ExchangeAllocation.listFromJson(m['exchanges']),
    kcal: (m['kcal'] as num?)?.toDouble(),
    proteinG: (m['protein_g'] as num?)?.toDouble(),
    carbG: (m['carb_g'] as num?)?.toDouble(),
    fatG: (m['fat_g'] as num?)?.toDouble(),
    exchangeGroup: switch (m['exchange_group']) {
      final String g when ExchangeGroup.values.any((e) => e.value == g) =>
        ExchangeGroup.fromValue(g),
      _ => null,
    },
    note: m['note'] as String?,
  );

  final String id;
  final String planDayId;
  final MealType mealType;

  /// Its place in the block, in one order shared with the block's dishes.
  final int sortOrder;

  /// The block of the day it sits in.
  final String? dayMealId;
  final String? foodId;

  /// The food's name as copied from the bank; null on a group portion
  /// (shown by its group's label instead).
  final String? name;
  final String? householdMeasure;
  final double? grams;
  final double portions;

  /// Exchanges for ALL portions (already multiplied).
  final List<ExchangeAllocation> allocations;
  final double? kcal;
  final double? proteinG;
  final double? carbG;
  final double? fatG;

  /// Set on a portion of a food group with no food chosen.
  final ExchangeGroup? exchangeGroup;

  /// A short line for the patient ("bread, rice or pasta"), at most 200
  /// characters (checked by the database).
  final String? note;

  /// Shown as a count of a food group ("2 Starch"), as the PDF prints it.
  bool get isGroupPortion => exchangeGroup != null;

  /// A group portion with no food and no name of its own: what the app
  /// writes. Only such a row is worked out again from its group; a row that
  /// also names a food (the database allows it) keeps its food.
  bool get isBareGroup =>
      exchangeGroup != null && foodId == null && name == null;

  static double _round(double v) => (v * 10).roundToDouble() / 10;

  MacroGrams get macros =>
      MacroGrams(carb: carbG ?? 0, protein: proteinG ?? 0, fat: fatG ?? 0);

  /// The same item at [count] portions: a bare group portion is worked
  /// out again from its group, anything else has its snapshot scaled (its
  /// exchanges, weight and nutrition were all taken for [portions]
  /// portions).
  MealFoodItem withPortions(double count, {String? Function()? note}) {
    final nextNote = note == null ? this.note : note();
    if (exchangeGroup case final group? when isBareGroup) {
      return MealFoodItem.fromGroup(
        group,
        id: id,
        planDayId: planDayId,
        mealType: mealType,
        portions: count,
        sortOrder: sortOrder,
        dayMealId: dayMealId,
        note: nextNote,
      );
    }
    final f = portions > 0 ? count / portions : 1.0;
    double? scale(double? v) => v == null ? null : _round(v * f);
    return MealFoodItem(
      id: id,
      planDayId: planDayId,
      mealType: mealType,
      sortOrder: sortOrder,
      dayMealId: dayMealId,
      foodId: foodId,
      name: name,
      householdMeasure: householdMeasure,
      grams: grams == null ? null : grams! * f,
      portions: count,
      allocations: [
        for (final a in allocations)
          ExchangeAllocation(group: a.group, count: a.count * f),
      ],
      kcal: scale(kcal),
      proteinG: scale(proteinG),
      carbG: scale(carbG),
      fatG: scale(fatG),
      exchangeGroup: exchangeGroup,
      note: nextNote,
    );
  }

  /// The row as inserted. The newer columns (migration
  /// 20261120110000_plan_style) are sent only when set, so a food added
  /// to a database before it is still taken.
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
    if (exchangeGroup != null) 'exchange_group': exchangeGroup!.value,
    if (note != null) 'note': note,
  };

  /// The row as updated: as inserted, with [note] always sent so that
  /// clearing it is saved too.
  Map<String, dynamic> toUpdateMap() => {...toInsertMap(), 'note': note};

  MealFoodItem copyWith({
    String? planDayId,
    String? id,
    String? Function()? dayMealId,
    int? sortOrder,
    MealType? mealType,
  }) => MealFoodItem(
    id: id ?? this.id,
    planDayId: planDayId ?? this.planDayId,
    mealType: mealType ?? this.mealType,
    sortOrder: sortOrder ?? this.sortOrder,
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
    exchangeGroup: exchangeGroup,
    note: note,
  );
}
