import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/meal_type.dart';
import '../../models/plan.dart';
import '../../models/plan_day.dart';
import '../../providers/plan_providers.dart';
import '../util/format.dart';

/// The database has no patient table: a plan carries the patient's name as
/// text. v2 shows patients by grouping plans on the folded name, so
/// "سارة أحمد" and "ساره احمد" are one person. Nothing is written back.
class Patient {
  Patient({required this.key, required this.name, required this.plans});

  /// Folded name: the identity used to group and to route.
  final String key;

  /// Display name, from the newest plan.
  final String name;

  /// Newest first.
  final List<Plan> plans;

  Plan get latest => plans.first;
  DateTime? get lastSeen => latest.createdAt;
  int get totalDays => plans.fold(0, (a, p) => a + p.durationDays);
  bool get hasRunningPlan => plans.any((p) => PlanTiming.of(p).isRunning);
  bool get fasts => plans.any((p) => p.fastingHours != null);
}

List<Patient> groupPatients(List<Plan> plans) {
  final groups = <String, List<Plan>>{};
  for (final p in plans) {
    final key = Fold.of(p.patientName);
    if (key.isEmpty) continue;
    groups.putIfAbsent(key, () => []).add(p);
  }
  final out = [
    for (final e in groups.entries)
      (e.value..sort(_newestFirst)).let(
        (list) => Patient(
          key: e.key,
          name: list.first.patientName.trim(),
          plans: list,
        ),
      ),
  ]..sort((a, b) => _newestFirst(a.latest, b.latest));
  return out;
}

int _newestFirst(Plan a, Plan b) {
  final da = a.createdAt, db = b.createdAt;
  if (da == null && db == null) return 0;
  if (da == null) return 1;
  if (db == null) return -1;
  return db.compareTo(da);
}

extension _Let<T> on T {
  R let<R>(R Function(T) f) => f(this);
}

final patientsProvider = Provider<AsyncValue<List<Patient>>>(
  (ref) => ref.watch(planListProvider).whenData(groupPatients),
);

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
    .where((t) => day.meals.any((m) => m.mealType == t))
    .length;
