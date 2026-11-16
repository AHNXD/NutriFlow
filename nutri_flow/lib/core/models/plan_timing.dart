import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_day.dart';

/// Where a plan stands in time, from its creation date and length. Plans
/// carry no start date, so creation is taken as day 1.
class PlanTiming {
  PlanTiming._(this.dayIndex, this.total);

  factory PlanTiming.of(Plan p, {DateTime? now}) {
    final created = p.createdAt;
    if (created == null) return PlanTiming._(null, p.durationDays);
    final today = _dateOnly(now ?? DateTime.now());
    final start = _dateOnly(created.toLocal());
    return PlanTiming._(today.difference(start).inDays + 1, p.durationDays);
  }

  /// 1-based day of the plan today; may exceed [total] once finished.
  final int? dayIndex;
  final int total;

  bool get isRunning =>
      dayIndex != null && dayIndex! >= 1 && dayIndex! <= total;
  bool get isFinished => dayIndex != null && dayIndex! > total;
  double get fraction =>
      dayIndex == null ? 0 : (dayIndex!.clamp(0, total) / total);

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
}

/// Plans created on each of the last seven days, oldest first.
({List<DateTime> days, List<int> counts}) lastSevenDays(
  List<Plan> plans, {
  DateTime? now,
}) {
  final today = PlanTiming._dateOnly(now ?? DateTime.now());
  final days = [for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i))];
  final counts = List.filled(7, 0);
  for (final p in plans) {
    final c = p.createdAt;
    if (c == null) continue;
    final d = PlanTiming._dateOnly(c.toLocal());
    final i = days.indexWhere((x) => x == d);
    if (i >= 0) counts[i]++;
  }
  return (days: days, counts: counts);
}

/// How many of a day's five slots hold at least one meal.
int filledSlots(PlanDay day) => MealType.planMealTypes
    .where(
      (t) =>
          day.meals.any((m) => m.mealType == t) ||
          day.foods.any((f) => f.mealType == t),
    )
    .length;
