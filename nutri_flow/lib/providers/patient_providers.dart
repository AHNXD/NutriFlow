import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/patient.dart';
import '../models/patient_measurement.dart';
import '../services/patient_service.dart';
import '../services/supabase_client_provider.dart';

final patientServiceProvider = Provider<PatientService>(
  (ref) => PatientService(ref.watch(supabaseClientProvider)),
);

final patientListProvider =
    AsyncNotifierProvider<PatientListNotifier, List<Patient>>(
      PatientListNotifier.new,
    );

class PatientListNotifier extends AsyncNotifier<List<Patient>> {
  PatientService get _service => ref.read(patientServiceProvider);

  @override
  Future<List<Patient>> build() => _service.fetchAll();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_service.fetchAll);
  }

  Future<Patient> create(Patient patient) async {
    final created = await _service.create(patient);
    state = AsyncData([...state.valueOrNull ?? [], created]);
    return created;
  }

  Future<Patient> updatePatient(Patient patient) async {
    final updated = await _service.update(patient);
    state = AsyncData([
      for (final p in state.valueOrNull ?? <Patient>[])
        if (p.id == updated.id) updated else p,
    ]);
    return updated;
  }

  Future<void> delete(String id) async {
    await _service.delete(id);
    state = AsyncData([
      for (final p in state.valueOrNull ?? <Patient>[])
        if (p.id != id) p,
    ]);
  }
}

/// One patient's measurements, oldest first.
final measurementsProvider =
    AsyncNotifierProvider.family<
      MeasurementsNotifier,
      List<PatientMeasurement>,
      String
    >(MeasurementsNotifier.new);

class MeasurementsNotifier
    extends FamilyAsyncNotifier<List<PatientMeasurement>, String> {
  PatientService get _service => ref.read(patientServiceProvider);

  @override
  Future<List<PatientMeasurement>> build(String patientId) =>
      _service.fetchMeasurements(patientId);

  Future<void> add(PatientMeasurement m) async {
    final created = await _service.addMeasurement(m);
    final list = [...state.valueOrNull ?? <PatientMeasurement>[], created]
      ..sort((a, b) => a.measuredOn.compareTo(b.measuredOn));
    state = AsyncData(list);
  }

  Future<void> remove(String id) async {
    await _service.deleteMeasurement(id);
    state = AsyncData([
      for (final m in state.valueOrNull ?? <PatientMeasurement>[])
        if (m.id != id) m,
    ]);
  }
}
