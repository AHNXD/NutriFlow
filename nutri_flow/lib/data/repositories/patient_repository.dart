import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/models/patient_measurement.dart';
import 'package:nutri_flow/data/repositories/list_page.dart';
import 'package:nutri_flow/data/repositories/patient_list_entry.dart';
import 'package:nutri_flow/data/repositories/whole_list.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Patients and their measurements (migrations 20261114110000_patients and
/// 20261114130000_patient_measurements). Row-level security scopes both
/// to the caller.
class PatientRepository {
  PatientRepository(this._client);
  final SupabaseClient _client;

  /// Every patient by name, however many (read [wholeListChunk] at a
  /// time). Prefer [fetchPage] for lists.
  Future<List<Patient>> fetchAll() async {
    final rows = await _client
        .from('patients')
        .select()
        .order('full_name', ascending: true)
        .order('id', ascending: true)
        .allRows();
    return [for (final r in rows) Patient.fromMap(r)];
  }

  /// One page of the caller's patients with a summary of their plans
  /// (`list_patients`), so a list needs neither every patient nor every
  /// plan. [query] matches the name, Arabic-insensitive (folded on the
  /// server the same way as Fold.of). [runningOnly] keeps patients with a
  /// plan running today on the device's clock ([now], for tests). Ordered
  /// by folded name, or by newest activity with [newestFirst]. At most 100
  /// a page (enforced on the server).
  Future<ListPage<PatientListEntry>> fetchPage({
    String query = '',
    PatientGoal? goal,
    bool runningOnly = false,
    bool newestFirst = false,
    int page = 0,
    int pageSize = 50,
    DateTime? now,
  }) async {
    final rows = await _client.rpc<dynamic>(
      'list_patients',
      params: {
        'query': query.trim(),
        'goal_filter': goal?.value,
        'running_only': runningOnly,
        'newest_first': newestFirst,
        'utc_offset_minutes': (now ?? DateTime.now()).timeZoneOffset.inMinutes,
        'page': page,
        'page_size': pageSize,
      },
    );
    return ListPage.fromRows(rows, PatientListEntry.fromRow);
  }

  Future<Patient> create(Patient patient) async {
    final row = await _client
        .from('patients')
        .insert(patient.toInsertMap())
        .select()
        .single();
    return Patient.fromMap(row);
  }

  Future<Patient> update(Patient patient) async {
    final row = await _client
        .from('patients')
        .update(patient.toInsertMap())
        .eq('id', patient.id)
        .select()
        .single();
    return Patient.fromMap(row);
  }

  /// Their plans stay (unlinked); their measurements go with them.
  Future<void> delete(String id) =>
      _client.from('patients').delete().eq('id', id);

  Future<List<PatientMeasurement>> fetchMeasurements(String patientId) async {
    final rows = await _client
        .from('patient_measurements')
        .select()
        .eq('patient_id', patientId)
        .order('measured_on');
    return [for (final r in rows) PatientMeasurement.fromMap(r)];
  }

  Future<PatientMeasurement> addMeasurement(PatientMeasurement m) async {
    final row = await _client
        .from('patient_measurements')
        .insert(m.toInsertMap())
        .select()
        .single();
    return PatientMeasurement.fromMap(row);
  }

  Future<void> deleteMeasurement(String id) =>
      _client.from('patient_measurements').delete().eq('id', id);
}
