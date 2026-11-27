import 'package:nutri_flow/core/models/measurement_field.dart';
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

  /// Oldest first ([PatientMeasurement.compare]), whatever order the
  /// server sends.
  Future<List<PatientMeasurement>> fetchMeasurements(String patientId) async {
    final rows = await _client
        .from('patient_measurements')
        .select()
        .eq('patient_id', patientId)
        .order('measured_on')
        .order('created_at')
        .order('id')
        .allRows();
    return [for (final r in rows) PatientMeasurement.fromMap(r)]
      ..sort(PatientMeasurement.compare);
  }

  Future<PatientMeasurement> addMeasurement(PatientMeasurement m) =>
      _measurementWrite(
        () => _client
            .from('patient_measurements')
            .insert(m.toInsertMap())
            .select()
            .single(),
      );

  /// Every column of [m] (a cleared value is cleared).
  Future<PatientMeasurement> updateMeasurement(PatientMeasurement m) =>
      _measurementWrite(
        () => _client
            .from('patient_measurements')
            .update(m.toUpdateMap())
            .eq('id', m.id)
            .select()
            .single(),
      );

  /// Undo of a delete: puts the same row back (same id and write time).
  Future<PatientMeasurement> restoreMeasurement(PatientMeasurement m) =>
      _measurementWrite(
        () => _client
            .from('patient_measurements')
            .insert(m.toRestoreMap())
            .select()
            .single(),
      );

  Future<void> deleteMeasurement(String id) =>
      _client.from('patient_measurements').delete().eq('id', id);

  /// The caller's own fields, archived ones included (history needs their
  /// labels), in their order.
  Future<List<MeasurementField>> fetchMeasurementFields() async {
    final rows = await _client
        .from('measurement_fields')
        .select()
        .order('sort_order')
        .order('created_at');
    return [for (final r in rows) MeasurementField.fromMap(r)]
      ..sort(MeasurementField.compare);
  }

  Future<MeasurementField> addMeasurementField(MeasurementField f) =>
      _fieldWrite(
        () => _client
            .from('measurement_fields')
            .insert(f.toInsertMap())
            .select()
            .single(),
      );

  /// Label, unit, decimals, range, order and archived, as in [f].
  Future<MeasurementField> updateMeasurementField(MeasurementField f) =>
      _fieldWrite(
        () => _client
            .from('measurement_fields')
            .update(f.toInsertMap())
            .eq('id', f.id)
            .select()
            .single(),
      );

  Future<PatientMeasurement> _measurementWrite(
    Future<Map<String, dynamic>> Function() write,
  ) async {
    try {
      return PatientMeasurement.fromMap(await write());
    } on PostgrestException catch (e) {
      throw MeasurementFailure.of(e) ?? e;
    }
  }

  Future<MeasurementField> _fieldWrite(
    Future<Map<String, dynamic>> Function() write,
  ) async {
    try {
      return MeasurementField.fromMap(await write());
    } on PostgrestException catch (e) {
      throw MeasurementFailure.of(e) ?? e;
    }
  }
}

/// Why the database refused a measurement or a field, so the sheet can say
/// it in words. Any other failure stays what it was.
enum MeasurementFailureCode {
  /// A value outside its range, blood pressure not as a pair, or a custom
  /// value its field does not accept (check constraints and triggers,
  /// SQLSTATE 23514/22023).
  rejected,

  /// The patient already has the most entries a record keeps (1000,
  /// `cap_rows_per_parent` on patient_measurements).
  entriesFull,

  /// The dietitian has the most fields in use (40 active) or kept (200,
  /// archived ones included).
  fieldsFull,

  /// Another live field already has this name (SQLSTATE 23505).
  duplicateLabel,
}

class MeasurementFailure implements Exception {
  const MeasurementFailure(this.code);

  final MeasurementFailureCode code;

  /// The caps raise 23514 like a range check; their message (the
  /// database's, never shown) tells them apart.
  static MeasurementFailure? of(PostgrestException e) => switch (e.code) {
    '23514' when e.message.contains('patient_measurements allows at most') =>
      const MeasurementFailure(MeasurementFailureCode.entriesFull),
    '23514' when e.message.contains('measurement_fields allows at most') =>
      const MeasurementFailure(MeasurementFailureCode.fieldsFull),
    '23514' ||
    '22023' ||
    'P0001' => const MeasurementFailure(MeasurementFailureCode.rejected),
    '23505' => const MeasurementFailure(MeasurementFailureCode.duplicateLabel),
    _ => null,
  };

  @override
  String toString() => 'MeasurementFailure(${code.name})';
}
