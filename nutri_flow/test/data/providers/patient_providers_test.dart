import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/measurement_kind.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/models/patient_measurement.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/data/repositories/patient_repository.dart';

import '../../support/fake_data.dart';
import 'offline_once.dart';

class _OfflineAtLaunch extends FakePatientRepository with OfflineOnce {
  _OfflineAtLaunch() : super(const FakeBehaviour());

  @override
  Future<List<Patient>> fetchAll() async {
    failFirstRead();
    return await super.fetchAll();
  }

  @override
  Future<List<PatientMeasurement>> fetchMeasurements(String patientId) async {
    failFirstRead();
    return await super.fetchMeasurements(patientId);
  }
}

ProviderContainer _container(PatientRepository repo) {
  final c = ProviderContainer(
    overrides: [patientRepositoryProvider.overrideWithValue(repo)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('a patient added after a failed first load shows everyone', () async {
    final repo = _OfflineAtLaunch();
    final c = _container(repo);
    final sub = c.listen(patientListProvider, (_, _) {});
    addTearDown(sub.close);
    await expectLater(
      c.read(patientListProvider.future),
      throwsA(isA<Offline>()),
    );
    final stored = (await repo.fetchAll()).length;

    await c
        .read(patientListProvider.notifier)
        .create(const Patient(id: '', fullName: 'نور'));

    final patients = await c.read(patientListProvider.future);
    expect(patients, hasLength(stored + 1));
  });

  test(
    'a measurement added after a failed first load keeps the history',
    () async {
      final repo = _OfflineAtLaunch();
      final c = _container(repo);
      final provider = measurementsProvider('pt-sara');
      final sub = c.listen(provider, (_, _) {});
      addTearDown(sub.close);
      await expectLater(c.read(provider.future), throwsA(isA<Offline>()));
      final stored = (await repo.fetchMeasurements('pt-sara')).length;

      await c
          .read(provider.notifier)
          .add(
            PatientMeasurement(
              id: '',
              patientId: 'pt-sara',
              measuredOn: fixtureToday,
              values: const {MeasurementKind.weight: 80.4},
            ),
          );

      final history = await c.read(provider.future);
      expect(history, hasLength(stored + 1));
      expect(history.last.weightKg, 80.4);
    },
  );
}
