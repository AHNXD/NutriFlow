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
    _apply((current) => [...current, created]);
    return created;
  }

  Future<Patient> updatePatient(Patient patient) async {
    final updated = await _repository.update(patient);
    _apply(
      (current) => [
        for (final p in current)
          if (p.id == updated.id) updated else p,
      ],
    );
    return updated;
  }

  Future<void> delete(String id) async {
    await _repository.delete(id);
    _apply(
      (current) => [
        for (final p in current)
          if (p.id != id) p,
      ],
    );
  }

  /// Applies a saved change to the loaded list. With no list loaded (the
  /// first fetch failed or is still running) there is nothing to patch:
  /// the list is fetched again, so it never shows the changed row as if
  /// it were all there is.
  void _apply(List<Patient> Function(List<Patient>) change) {
    final current = state.valueOrNull;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    state = AsyncData(change(current));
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
    _apply(
      (current) =>
          [...current, created]
            ..sort((a, b) => a.measuredOn.compareTo(b.measuredOn)),
    );
  }

  Future<void> remove(String id) async {
    await _repository.deleteMeasurement(id);
    _apply(
      (current) => [
        for (final m in current)
          if (m.id != id) m,
      ],
    );
  }

  /// As [PatientListNotifier]: patch the loaded list, or fetch it again.
  void _apply(
    List<PatientMeasurement> Function(List<PatientMeasurement>) change,
  ) {
    final current = state.valueOrNull;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    state = AsyncData(change(current));
  }
}
