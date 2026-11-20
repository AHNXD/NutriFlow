import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/block_items.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/plan_meal.dart';

PlanMeal _dish(String id, int order) => PlanMeal(
  id: id,
  planDayId: 'd',
  mealType: MealType.lunch,
  sortOrder: order,
);

MealFoodItem _portion(String id, int order) => MealFoodItem(
  id: id,
  planDayId: 'd',
  mealType: MealType.lunch,
  name: id,
  sortOrder: order,
);

List<String> _ids(List<BlockItem> items) => [
  for (final i in items)
    switch (i) {
      DishItem(:final meal) => meal.id,
      PortionItem(:final food) => food.id,
    },
];

void main() {
  test('dishes and portions list by their shared place', () {
    final merged = mergeBlockItems(
      [_dish('soup', 0), _dish('rice', 2)],
      [_portion('bread', 1), _portion('fruit', 3)],
    );
    expect(_ids(merged), ['soup', 'bread', 'rice', 'fruit']);
  });

  test(
    'at the same place a dish comes first, and each kind keeps its order',
    () {
      final merged = mergeBlockItems(
        [_dish('a', 0), _dish('b', 0)],
        [_portion('x', 0), _portion('y', 0)],
      );
      expect(_ids(merged), ['a', 'b', 'x', 'y']);
    },
  );

  test('a new item goes one past the last place of either kind', () {
    expect(nextSortOrder(const [], const []), 0);
    expect(nextSortOrder([_dish('a', 4)], [_portion('x', 1)]), 5);
    expect(nextSortOrder([_dish('a', 0)], [_portion('x', 7)]), 8);
  });
}
