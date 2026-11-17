import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/core/models/ingredient.dart';
import 'package:nutri_flow/core/models/recipe.dart';

void main() {
  group('Ingredient.listFromJson', () {
    test('reads the stored list', () {
      final list = Ingredient.listFromJson([
        {'item': 'زبادي', 'amount': 300, 'unit': 'غ'},
        {
          'item': 'صوص',
          'sub': {
            'ingredients': [
              {'item': 'مايونيز'},
            ],
            'steps': ['يُخلط'],
          },
        },
      ]);
      expect(list.map((i) => i.item), ['زبادي', 'صوص']);
      expect(list.first.amount, '300');
      expect(list.last.sub!.steps, ['يُخلط']);
    });

    test('a malformed row does not fail the whole recipe list', () {
      expect(Ingredient.listFromJson('زبادي، خيار'), isEmpty);
      expect(Ingredient.listFromJson({'item': 'x'}), isEmpty);
      expect(
        Ingredient.listFromJson([
          'نص',
          {'item': 'خيار', 'unit': 2},
          null,
        ]).single.unit,
        '2',
      );
      expect(
        Ingredient.fromMap({
          'item': 'صوص',
          'sub': {
            'ingredients': [
              {'item': 'ثوم'},
            ],
            'steps': 'اخلط',
          },
        }).sub!.steps,
        isEmpty,
      );
      final recipe = Recipe.fromMap({
        'id': 'r',
        'name': 'سلطة',
        'ingredients': {'broken': true},
      });
      expect(recipe.ingredients, isEmpty);
    });
  });

  test('ExchangeAllocation.listFromJson skips what is not an allocation', () {
    expect(ExchangeAllocation.listFromJson('2 starch'), isEmpty);
    final list = ExchangeAllocation.listFromJson([
      {'group': 'meat', 'count': 2},
      7,
    ]);
    expect(list.single.count, 2);
  });
}
