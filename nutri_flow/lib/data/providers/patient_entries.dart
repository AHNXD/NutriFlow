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

/// One patient with their plans; null when there is no such patient. Reads
/// the patient's own plans ([patientPlansProvider]), not every plan. While
/// either reloads, the entry loaded before stays (AsyncValue keeps it).
final AutoDisposeFutureProviderFamily<PatientEntry?, String>
patientEntryProvider = FutureProvider.autoDispose.family<PatientEntry?, String>(
  (ref, id) async {
    final patients = await ref.watch(patientListProvider.future);
    final record = patients.where((p) => p.id == id).firstOrNull;
    if (record == null) return null;
    final plans = await ref.watch(
      patientPlansProvider((id: id, name: record.fullName)).future,
    );
    return joinPatients([record], plans).single;
  },
);
