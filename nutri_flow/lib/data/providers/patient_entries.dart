import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_timing.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';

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
  final out =
      [
        for (final p in patients)
          PatientEntry(record: p, plans: [...?byId[p.id]]..sort(_newestFirst)),
      ]..sort((a, b) {
        final da = a.lastSeen;
        final db = b.lastSeen;
        if (da == null && db == null) return a.name.compareTo(b.name);
        if (da == null) return 1;
        if (db == null) return -1;
        return db.compareTo(da);
      });
  return out;
}

int _newestFirst(Plan a, Plan b) {
  final da = a.createdAt;
  final db = b.createdAt;
  if (da == null && db == null) return 0;
  if (da == null) return 1;
  if (db == null) return -1;
  return db.compareTo(da);
}

/// Patients with their plans, once both lists have loaded.
///
/// A list that failed with nothing loaded fails the join. One that has
/// data is used even after a failed refresh, and that failure is carried
/// forward (an error with the loaded value) so a screen can say the list
/// may be out of date instead of showing it as fresh.
final patientsProvider = Provider<AsyncValue<List<PatientEntry>>>((ref) {
  final patients = ref.watch(patientListProvider);
  final plans = ref.watch(planListProvider);
  final lists = <AsyncValue<Object>>[patients, plans];
  for (final list in lists) {
    if (list case AsyncValue(
      :final error?,
      :final stackTrace?,
      hasValue: false,
    )) {
      return AsyncError(error, stackTrace);
    }
  }
  final joined = switch ((patients.valueOrNull, plans.valueOrNull)) {
    (final patientRows?, final planRows?) => AsyncData(
      joinPatients(patientRows, planRows),
    ),
    _ => null,
  };
  if (joined == null) return const AsyncLoading();
  for (final list in lists) {
    if (list case AsyncValue(:final error?, :final stackTrace?)) {
      return AsyncError<List<PatientEntry>>(
        error,
        stackTrace,
      ).copyWithPrevious(joined);
    }
  }
  return joined;
});
