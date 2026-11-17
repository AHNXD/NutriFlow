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

/// Plans load once; every later fetch (a refresh) is offline.
class _PlansRefreshOffline extends FakePlanRepository {
  _PlansRefreshOffline() : super(const FakeBehaviour());

  var _fetched = false;

  @override
  Future<List<Plan>> fetchPlans() async {
    if (_fetched) throw const Offline();
    _fetched = true;
    return await super.fetchPlans();
  }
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

  test('a failed refresh keeps the list and carries the error', () async {
    final c = _container(plans: _PlansRefreshOffline());
    await c.read(patientListProvider.future);
    await c.read(planListProvider.future);
    final before = c.read(patientsProvider).requireValue;

    await c.read(planListProvider.notifier).refresh();

    final value = c.read(patientsProvider);
    expect(value.error, isA<Offline>());
    expect(value.valueOrNull, hasLength(before.length));
  });

  test('a patient with no plans gets an empty list of their own', () {
    const lone = Patient(id: 'p9', fullName: 'وحيد');
    final entries = joinPatients([lone], const []);
    expect(entries.single.plans, isEmpty);
    expect(entries.single.latest, isNull);
  });
}
