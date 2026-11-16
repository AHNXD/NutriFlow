import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/models/patient_measurement.dart';
import 'package:nutri_flow/data/repositories/patient_repository.dart';
import 'package:nutri_flow/services/supabase_client.dart';

final patientRepositoryProvider = Provider<PatientRepository>(
  (ref) => PatientRepository(ref.watch(supabaseClientProvider)),
);

final patientListProvider =
    AsyncNotifierProvider<PatientListNotifier, List<Patient>>(
      PatientListNotifier.new,
    );

class PatientListNotifier extends AsyncNotifier<List<Patient>> {
  PatientRepository get _repository => ref.read(patientRepositoryProvider);

  @override
  Future<List<Patient>> build() => _repository.fetchAll();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_repository.fetchAll);
  }

  Future<Patient> create(Patient patient) async {
    final created = await _repository.create(patient);
    state = AsyncData([...state.valueOrNull ?? [], created]);
    return created;
  }

  Future<Patient> updatePatient(Patient patient) async {
    final updated = await _repository.update(patient);
    state = AsyncData([
      for (final p in state.valueOrNull ?? <Patient>[])
        if (p.id == updated.id) updated else p,
    ]);
    return updated;
  }

  Future<void> delete(String id) async {
    await _repository.delete(id);
    state = AsyncData([
      for (final p in state.valueOrNull ?? <Patient>[])
        if (p.id != id) p,
    ]);
  }
}

/// One patient's measurements, oldest first.
final AsyncNotifierProviderFamily<
  MeasurementsNotifier,
  List<PatientMeasurement>,
  String
>
measurementsProvider =
    AsyncNotifierProvider.family<
      MeasurementsNotifier,
      List<PatientMeasurement>,
      String
    >(MeasurementsNotifier.new);

class MeasurementsNotifier
    extends FamilyAsyncNotifier<List<PatientMeasurement>, String> {
  PatientRepository get _repository => ref.read(patientRepositoryProvider);

  @override
  Future<List<PatientMeasurement>> build(String patientId) =>
      _repository.fetchMeasurements(patientId);

  Future<void> add(PatientMeasurement m) async {
    final created = await _repository.addMeasurement(m);
    final list = [...state.valueOrNull ?? <PatientMeasurement>[], created]
      ..sort((a, b) => a.measuredOn.compareTo(b.measuredOn));
    state = AsyncData(list);
  }

  Future<void> remove(String id) async {
    await _repository.deleteMeasurement(id);
    state = AsyncData([
      for (final m in state.valueOrNull ?? <PatientMeasurement>[])
        if (m.id != id) m,
    ]);
  }
}
