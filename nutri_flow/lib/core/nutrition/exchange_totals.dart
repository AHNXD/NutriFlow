import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';

/// The exchanges in [allocations], summed per group: in the groups' own
/// order (milk to fat), with the groups that sum to nothing left out.
///
/// Sums are rounded to hundredths, so halves added up read as the number
/// a dietitian expects (0.1 + 0.2 is 0.3, not 0.30000000000000004).
List<ExchangeAllocation> sumExchanges(
  Iterable<ExchangeAllocation> allocations,
) {
  final totals = <ExchangeGroup, double>{};
  for (final a in allocations) {
    totals[a.group] = (totals[a.group] ?? 0) + a.count;
  }
  return [
    for (final g in ExchangeGroup.values)
      if (totals[g] ?? 0 case final n when (n * 100).round() > 0)
        ExchangeAllocation(group: g, count: (n * 100).round() / 100),
  ];
}
