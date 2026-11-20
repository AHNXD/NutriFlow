import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';

void main() {
  group('a portion of a food group', () {
    final starch = MealFoodItem.fromGroup(
      ExchangeGroup.starch,
      planDayId: 'day-1',
      mealType: MealType.breakfast,
      portions: 2,
      sortOrder: 3,
      dayMealId: 'b1',
      note: 'خبز أو أرز',
    );

    test('holds the group, its count as exchanges and no food', () {
      expect(starch.isGroupPortion, isTrue);
      expect(starch.foodId, isNull);
      expect(starch.name, isNull);
      expect(starch.exchangeGroup, ExchangeGroup.starch);
      expect(starch.portions, 2);
      expect(
        [for (final a in starch.allocations) (a.group, a.count)],
        [(ExchangeGroup.starch, 2.0)],
      );
      expect((starch.sortOrder, starch.dayMealId), (3, 'b1'));
    });

    test('takes its nutrition from the group, as a bank food would', () {
      // Starch: 15 g carb, 3 g protein, 1 g fat an exchange.
      expect((starch.carbG, starch.proteinG, starch.fatG), (30.0, 6.0, 2.0));
      const food = ExchangeFood(
        id: 'f',
        name: 'خبز',
        allocations: [
          ExchangeAllocation(group: ExchangeGroup.starch, count: 1),
        ],
      );
      final same = MealFoodItem.fromFood(
        food,
        planDayId: 'day-1',
        mealType: MealType.breakfast,
        portions: 2,
      );
      expect(starch.kcal, same.kcal);
      expect(starch.kcal, 162);
    });

    test('is stored with its group and note, and no name', () {
      final row = starch.toInsertMap();
      expect(row['exchange_group'], 'starch');
      expect(row['note'], 'خبز أو أرز');
      expect(row['name'], isNull);
      expect(row['food_id'], isNull);
      expect(row['exchanges'], [
        {'group': 'starch', 'count': 2.0},
      ]);
    });

    test('reads back with a null name', () {
      final read = MealFoodItem.fromMap({
        ...starch.toInsertMap(),
        'id': 'fi1',
        'name': null,
      });
      expect(read.name, isNull);
      expect(read.exchangeGroup, ExchangeGroup.starch);
      expect(read.note, 'خبز أو أرز');
      expect(read.portions, 2);
      expect(read.isGroupPortion, isTrue);
    });

    test('copied (a day, a template, an Undo) keeps every field', () {
      final copy = starch.copyWith(
        id: '',
        planDayId: 'day-4',
        dayMealId: () => 'b4',
      );
      expect(copy.planDayId, 'day-4');
      expect(copy.dayMealId, 'b4');
      expect(copy.exchangeGroup, ExchangeGroup.starch);
      expect(copy.note, 'خبز أو أرز');
      expect(copy.name, isNull);
      expect(
        copy.toInsertMap()
          ..remove('plan_day_id')
          ..remove('day_meal_id'),
        {
          ...starch.toInsertMap()
            ..remove('plan_day_id')
            ..remove('day_meal_id'),
        },
      );
    });

    test('at a new count is worked out again from its group', () {
      final more = starch.withPortions(3);
      expect(more.portions, 3);
      expect(more.allocations.single.count, 3);
      expect(more.carbG, 45);
      expect(more.note, 'خبز أو أرز');
      expect(starch.withPortions(3, note: () => null).note, isNull);
    });
  });

  group('a bank food', () {
    const bread = ExchangeFood(
      id: 'x1',
      name: 'خبز عربي',
      householdMeasure: 'نصف رغيف',
      grams: 30,
      allocations: [
        ExchangeAllocation(group: ExchangeGroup.starch, count: 1),
        ExchangeAllocation(group: ExchangeGroup.fat, count: 0.5),
      ],
    );
    final item = MealFoodItem.fromFood(
      bread,
      planDayId: 'day-1',
      mealType: MealType.lunch,
      portions: 2,
    );

    test('carries no group of its own and sends none', () {
      expect(item.exchangeGroup, isNull);
      expect(item.isGroupPortion, isFalse);
      expect(item.toInsertMap().containsKey('exchange_group'), isFalse);
      expect(item.toInsertMap().containsKey('note'), isFalse);
      // An update sends the note, so a cleared one is saved.
      expect(item.toUpdateMap()['note'], isNull);
      expect(item.toUpdateMap().containsKey('note'), isTrue);
    });

    test('at a new count scales its snapshot', () {
      final one = item.withPortions(1);
      expect(one.portions, 1);
      expect(one.grams, 30);
      expect(
        [for (final a in one.allocations) (a.group, a.count)],
        [(ExchangeGroup.starch, 1.0), (ExchangeGroup.fat, 0.5)],
      );
      expect(one.kcal, closeTo(item.kcal! / 2, 0.1));
      expect((one.name, one.foodId), ('خبز عربي', 'x1'));
    });

    test('tagged with a group keeps its food at a new count', () {
      // The database allows a food that also names a group; the app never
      // writes one, but editing it must not drop the food.
      final tagged = MealFoodItem.fromMap({
        ...item.toInsertMap(),
        'id': 'fi3',
        'exchange_group': 'starch',
      });
      expect(tagged.isGroupPortion, isTrue);
      expect(tagged.isBareGroup, isFalse);
      final one = tagged.withPortions(1);
      expect(
        (one.id, one.name, one.foodId, one.householdMeasure, one.grams),
        ('fi3', 'خبز عربي', 'x1', 'نصف رغيف', 30.0),
      );
      expect(one.exchangeGroup, ExchangeGroup.starch);
      expect(
        [for (final a in one.allocations) (a.group, a.count)],
        [(ExchangeGroup.starch, 1.0), (ExchangeGroup.fat, 0.5)],
      );
      expect(one.toUpdateMap()['food_id'], 'x1');
    });

    test('a row with an unknown group reads as a plain food', () {
      final read = MealFoodItem.fromMap({
        ...item.toInsertMap(),
        'id': 'fi2',
        'exchange_group': 'candy',
      });
      expect(read.exchangeGroup, isNull);
      expect(read.name, 'خبز عربي');
    });
  });
}
