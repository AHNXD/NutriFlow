import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/meal_type.dart';
import '../../models/patient.dart';
import '../../models/plan.dart';
import '../../models/plan_day.dart';
import '../../providers/patient_providers.dart';
import '../../providers/plan_providers.dart';

/// A patient record with their plans (newest first). Plans attach by
/// `patient_id`; a plan made without a link (by the legacy UI, after the
/// migration) attaches to the patient whose trimmed name matches — the
/// same rule the migration's backfill used.
class PatientEntry {
  PatientEntry({required this.record, required this.plans});

  final Patient record;
  final List<Plan> plans;

  String get id => record.id;
  String get name => record.fullName;
  Plan? get latest => plans.firstOrNull;
  DateTime? get lastSeen => latest?.createdAt ?? record.createdAt;
  int get totalDays => plans.fold(0, (a, p) => a + p.durationDays);
  bool get hasRunningPlan => plans.any((p) => PlanTiming.of(p).isRunning);

  /// The newest plan that carries calculator targets.
  Plan? get latestWithTargets => plans.where((p) => p.hasTargets).firstOrNull;
}

List<PatientEntry> joinPatients(List<Patient> patients, List<Plan> plans) {
  String norm(String s) => s.trim().toLowerCase();
  final byId = {for (final p in patients) p.id: <Plan>[]};
  final byName = <String, String>{
    for (final p in patients) norm(p.fullName): p.id,
  };
  for (final plan in plans) {
    final id = plan.patientId ?? byName[norm(plan.patientName)];
    byId[id]?.add(plan);
  }
  final out = [
    for (final p in patients)
      PatientEntry(record: p, plans: byId[p.id]!..sort(_newestFirst)),
  ]..sort((a, b) {
      final da = a.lastSeen, db = b.lastSeen;
      if (da == null && db == null) return a.name.compareTo(b.name);
      if (da == null) return 1;
      if (db == null) return -1;
      return db.compareTo(da);
    });
  return out;
}

int _newestFirst(Plan a, Plan b) {
  final da = a.createdAt, db = b.createdAt;
  if (da == null && db == null) return 0;
  if (da == null) return 1;
  if (db == null) return -1;
  return db.compareTo(da);
}

/// Patients with their plans, once both lists have loaded.
final patientsProvider = Provider<AsyncValue<List<PatientEntry>>>((ref) {
  final patients = ref.watch(patientListProvider);
  final plans = ref.watch(planListProvider);
  if (patients.hasError && !patients.hasValue) {
    return AsyncError(patients.error!, patients.stackTrace!);
  }
  if (plans.hasError && !plans.hasValue) {
    return AsyncError(plans.error!, plans.stackTrace!);
  }
  if (!patients.hasValue || !plans.hasValue) return const AsyncLoading();
  return AsyncData(joinPatients(patients.value!, plans.value!));
});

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
