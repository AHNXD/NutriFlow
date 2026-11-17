import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/data/providers/patient_entries.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/data/repositories/list_page.dart';

import '../../support/fake_data.dart';
import 'offline_once.dart';

/// No plan can be read.
class _PlansOffline extends FakePlanRepository {
  _PlansOffline() : super(const FakeBehaviour());

  @override
  Future<List<Plan>> fetchPlans() async => throw const Offline();
}

/// Records what was asked; also holds a plan saved without a link under
/// Sara's name (the legacy UI) and one linked to someone else.
class _Asked extends FakePlanRepository {
  _Asked() : super(const FakeBehaviour());

  final asked = <({String query, String? patientId})>[];

  @override
  Future<List<Plan>> fetchPlans() async => [
    ...await super.fetchPlans(),
    Plan(
      id: 'legacy',
      patientName: ' سارة أحمد ',
      dietitianName: 'د',
      createdAt: DateTime(2026, 10, 2),
    ),
    Plan(
      id: 'other-sara',
      patientName: 'سارة أحمد',
      dietitianName: 'د',
      patientId: 'pt-other',
      createdAt: DateTime(2026, 10),
    ),
  ];

  @override
  Future<ListPage<Plan>> fetchPlansPage({
    String query = '',
    String? patientId,
    int page = 0,
    int pageSize = 50,
  }) {
    asked.add((query: query, patientId: patientId));
    return super.fetchPlansPage(
      query: query,
      patientId: patientId,
      page: page,
      pageSize: pageSize,
    );
  }
}

ProviderContainer _container(FakePlanRepository plans) {
  final c = ProviderContainer(
    overrides: [
      patientRepositoryProvider.overrideWithValue(
        FakePatientRepository(const FakeBehaviour()),
      ),
      planRepositoryProvider.overrideWithValue(plans),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('a patient comes with their own plans, asked for by id', () async {
    final repo = _Asked();
    final c = _container(repo);
    final sub = c.listen(patientEntryProvider('pt-sara'), (_, _) {});
    addTearDown(sub.close);

    final sara = await c.read(patientEntryProvider('pt-sara').future);

    expect(sara?.plans.map((p) => p.id), [samplePlanId, 'legacy']);
    expect(
      repo.asked,
      everyElement(
        predicate<({String query, String? patientId})>(
          (a) => a.patientId == 'pt-sara' || a.query.isNotEmpty,
        ),
      ),
      reason: 'never every plan',
    );
  });

  test('a patient who is not there is null', () async {
    final c = _container(FakePlanRepository(const FakeBehaviour()));
    final sub = c.listen(patientEntryProvider('pt-gone'), (_, _) {});
    addTearDown(sub.close);
    expect(await c.read(patientEntryProvider('pt-gone').future), isNull);
  });

  test('plans that cannot be read fail the patient', () async {
    final c = _container(_PlansOffline());
    final sub = c.listen(patientEntryProvider('pt-sara'), (_, _) {});
    addTearDown(sub.close);
    await expectLater(
      c.read(patientEntryProvider('pt-sara').future),
      throwsA(isA<Offline>()),
    );
  });

  test('a patient with no plans gets an empty list of their own', () {
    const lone = Patient(id: 'p9', fullName: 'وحيد');
    final entries = joinPatients([lone], const []);
    expect(entries.single.plans, isEmpty);
    expect(entries.single.latest, isNull);
  });
}
