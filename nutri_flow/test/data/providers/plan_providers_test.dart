import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';

import '../../support/fake_data.dart';
import 'offline_once.dart';

class _OfflineAtLaunch extends FakePlanRepository with OfflineOnce {
  _OfflineAtLaunch() : super(const FakeBehaviour());

  @override
  Future<List<Plan>> fetchPlans() async {
    failFirstRead();
    return await super.fetchPlans();
  }
}

void main() {
  test('a plan made after a failed first load shows every plan', () async {
    final repo = _OfflineAtLaunch();
    final c = ProviderContainer(
      overrides: [planRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(c.dispose);
    final sub = c.listen(planListProvider, (_, _) {});
    addTearDown(sub.close);
    await expectLater(c.read(planListProvider.future), throwsA(isA<Offline>()));
    final stored = (await repo.fetchPlans()).length;

    final created = await c
        .read(planListProvider.notifier)
        .create(
          const Plan(id: '', patientName: 'سارة', dietitianName: 'د. لينا'),
        );

    final plans = await c.read(planListProvider.future);
    expect(plans, hasLength(stored + 1));
    expect(plans.map((p) => p.id), contains(created.id));
  });
}
