import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';

final AppLocalizations _ar = lookupAppLocalizations(const Locale('ar'));

void main() {
  group('exchanges as stored', () {
    test('a value of the wrong type reads as the fallback, not a crash', () {
      // A public food written by another client: a numeric group and a
      // count sent as text must not fail every search it appears in.
      final list = ExchangeAllocation.listFromJson([
        {'group': 7, 'count': '2'},
        {'group': 'meat', 'count': 'كثير'},
        {'group': 'fat', 'count': null},
        {'group': 'milk', 'count': 1.5},
      ]);

      expect(
        [for (final a in list) a.group],
        [
          ExchangeGroup.starch,
          ExchangeGroup.meat,
          ExchangeGroup.fat,
          ExchangeGroup.milk,
        ],
      );
      expect([for (final a in list) a.count], [2, 0, 0, 1.5]);
    });

    test('a food row with malformed exchanges still parses', () {
      final food = ExchangeFood.fromMap({
        'id': 'f1',
        'name': 'فول',
        'exchanges': [
          {'group': 'starch', 'count': '1'},
        ],
      });
      expect(food.allocations.single.count, 1);
    });
  });

  group('summary', () {
    test('a count that rounds to a whole number shows no ".0"', () {
      const food = ExchangeFood(
        id: 'f1',
        name: 'خبز',
        allocations: [
          ExchangeAllocation(group: ExchangeGroup.starch, count: 1.96),
          ExchangeAllocation(group: ExchangeGroup.fat, count: 0.5),
        ],
      );
      expect(food.summary(_ar), '2 نشويات · 0.5 دهون');
    });

    test('a food without exchanges says so', () {
      expect(const ExchangeFood(id: 'f1', name: 'ماء').summary(_ar), 'بلا حصص');
    });
  });
}
