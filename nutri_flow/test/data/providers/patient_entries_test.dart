import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/data/providers/patient_entries.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';

import '../../support/fake_data.dart';
import 'offline_once.dart';

class _PlansOffline extends FakePlanRepository {
  _PlansOffline() : super(const FakeBehaviour());

  @override
  Future<List<Plan>> fetchPlans() async => throw const Offline();
}

ProviderContainer _container({FakePlanRepository? plans}) {
  final c = ProviderContainer(
    overrides: [
      patientRepositoryProvider.overrideWithValue(
        FakePatientRepository(const FakeBehaviour()),
      ),
      planRepositoryProvider.overrideWithValue(
        plans ?? FakePlanRepository(const FakeBehaviour()),
      ),
    ],
  );
  addTearDown(c.dispose);
  final sub = c.listen(patientsProvider, (_, _) {});
  addTearDown(sub.close);
  return c;
}

void main() {
  test(
    'loading until both lists are in, then each patient with plans',
    () async {
      final c = _container();
      expect(c.read(patientsProvider), isA<AsyncLoading<Object?>>());

      final patients = await c.read(patientListProvider.future);
      await c.read(planListProvider.future);

      final entries = c.read(patientsProvider).requireValue;
      expect(entries, hasLength(patients.length));
      final sara = entries.firstWhere((e) => e.id == 'pt-sara');
      expect(sara.plans.map((p) => p.id), contains(samplePlanId));
    },
  );

  test('plans that failed with nothing loaded fail the list', () async {
    final c = _container(plans: _PlansOffline());
    await c.read(patientListProvider.future);
    await expectLater(c.read(planListProvider.future), throwsA(isA<Offline>()));

    final value = c.read(patientsProvider);
    expect(value.hasError, isTrue);
    expect(value.error, isA<Offline>());
  });

  test('a patient with no plans gets an empty list of their own', () {
    const lone = Patient(id: 'p9', fullName: 'وحيد');
    final entries = joinPatients([lone], const []);
    expect(entries.single.plans, isEmpty);
    expect(entries.single.latest, isNull);
  });
}
