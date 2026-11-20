import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/core/nutrition/exchange_totals.dart';

ExchangeAllocation _a(ExchangeGroup g, double n) =>
    ExchangeAllocation(group: g, count: n);

void main() {
  test('sums per group, in the groups own order', () {
    final totals = sumExchanges([
      _a(ExchangeGroup.fat, 1),
      _a(ExchangeGroup.starch, 2),
      _a(ExchangeGroup.milk, 1),
      _a(ExchangeGroup.starch, 0.5),
    ]);
    expect(
      [for (final t in totals) (t.group, t.count)],
      [
        (ExchangeGroup.milk, 1.0),
        (ExchangeGroup.starch, 2.5),
        (ExchangeGroup.fat, 1.0),
      ],
    );
  });

  test('groups that sum to nothing are left out', () {
    expect(sumExchanges(const []), isEmpty);
    expect(sumExchanges([_a(ExchangeGroup.fruit, 0)]), isEmpty);
  });

  test('tenths add up to what a dietitian expects', () {
    final totals = sumExchanges([
      _a(ExchangeGroup.meat, 0.1),
      _a(ExchangeGroup.meat, 0.2),
    ]);
    expect(totals.single.count, 0.3);
  });
}
