import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/plans/plans_screen.dart';
import 'package:nutri_flow/routing/app_shell.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart';

/// Plans load once, then the network drops.
class _PlansGoOffline extends FakePlanRepository {
  _PlansGoOffline() : super(const FakeBehaviour());

  bool offline = false;

  @override
  Future<List<Plan>> fetchPlans() async {
    if (offline) throw Exception('SocketException: Failed host lookup');
    return await super.fetchPlans();
  }
}

void main() {
  setUpAll(loadInkFonts);

  testWidgets('a failed refresh keeps the list and says it failed', (
    tester,
  ) async {
    setWindow(tester, phone);
    setLook(tester);
    final repo = _PlansGoOffline();
    await tester.pumpWidget(
      inkApp(
        home: const AppShell(initial: AppTab.plans),
        overrides: [planRepositoryProvider.overrideWithValue(repo)],
      ),
    );
    await settleInk(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PlansScreen)),
    );
    final name = container.read(planListProvider).requireValue.first;
    final plans = find.descendant(
      of: find.byType(PlansScreen),
      matching: find.text(name.patientName),
    );
    expect(plans, findsWidgets);
    expect(find.text('تعذّر تحديث الخطط'), findsNothing);

    repo.offline = true;
    await container.read(planListProvider.notifier).refresh();
    await settleInk(tester);

    expect(plans, findsWidgets, reason: 'stale list kept');
    expect(find.text('تعذّر تحديث الخطط'), findsOneWidget);

    repo.offline = false;
    await tester.tap(find.text('إعادة المحاولة'));
    await settleInk(tester);
    expect(find.text('تعذّر تحديث الخطط'), findsNothing);
    expect(plans, findsWidgets);
  });
}
