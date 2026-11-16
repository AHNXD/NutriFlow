import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/models/patient_measurement.dart';

/// Patients and their measurements (migrations 20261114110000_patients and
/// 20261114130000_patient_measurements). Row-level security scopes both
/// to the caller.
class PatientRepository {
  PatientRepository(this._client);
  final SupabaseClient _client;

  Future<List<Patient>> fetchAll() async {
    final rows = await _client.from('patients').select().order('full_name');
    return (rows as List)
        .map((r) => Patient.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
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
    return (rows as List)
        .map(
          (r) =>
              PatientMeasurement.fromMap(Map<String, dynamic>.from(r as Map)),
        )
        .toList();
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
