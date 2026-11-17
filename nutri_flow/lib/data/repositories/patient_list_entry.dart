import 'package:nutri_flow/core/models/patient.dart';

/// A patient as the paged list shows them: the record plus a summary of
/// their plans, computed on the server in one pass (`list_patients`), so
/// the list does not need every plan loaded.
class PatientListEntry {
  const PatientListEntry({
    required this.record,
    this.planCount = 0,
    this.totalDays = 0,
    this.lastPlanAt,
    this.runningUntil,
  });

  /// A `list_patients` row, or null when it carries no patient.
  static PatientListEntry? fromRow(Map<String, dynamic> row) {
    final patient = row['patient'];
    if (patient is! Map<String, dynamic> || patient['id'] is! String) {
      return null;
    }
    final last = row['last_plan_at'];
    final until = row['running_until'];
    return PatientListEntry(
      record: Patient.fromMap(patient),
      planCount: _count(row['plan_count']),
      totalDays: _count(row['total_days']),
      lastPlanAt: last is String ? DateTime.tryParse(last) : null,
      runningUntil: until is String ? DateTime.tryParse(until) : null,
    );
  }

  /// A count column; 0 when absent or not a number (never a cast error).
  static int _count(Object? value) => value is num ? value.toInt() : 0;

  final Patient record;
  final int planCount;

  /// Days across all their plans.
  final int totalDays;

  /// When their newest plan was made.
  final DateTime? lastPlanAt;

  /// The last day any of their plans runs (a date on the device's clock,
  /// as sent in `utc_offset_minutes`), or null with no plans.
  final DateTime? runningUntil;

  String get id => record.id;

  /// Whether a plan of theirs runs today (same rule as PlanTiming).
  bool hasRunningPlan({DateTime? now}) {
    final until = runningUntil;
    if (until == null) return false;
    final t = now ?? DateTime.now();
    final today = DateTime(t.year, t.month, t.day);
    return !DateTime(until.year, until.month, until.day).isBefore(today);
  }

  /// When they were last seen: their newest plan, else when added.
  DateTime? get lastSeen => lastPlanAt ?? record.createdAt;
}
