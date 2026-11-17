import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/data/providers/paged_list.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/data/repositories/list_page.dart';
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

/// Five finished plans, «مريض 0» newest; pages can be held back or fail.
class _FivePlans extends FakePlanRepository {
  _FivePlans({this.none = false}) : super(const FakeBehaviour());

  final bool none;

  /// While set, page 1 waits for it.
  Completer<void>? holdSecondPage;

  /// Page 1 fails.
  bool secondPageFails = false;

  final asked = <({String query, int page})>[];

  @override
  Future<List<Plan>> fetchPlans() async => [
    if (!none)
      for (var i = 0; i < 5; i++)
        Plan(
          id: 'p$i',
          patientName: 'مريض $i',
          dietitianName: 'د',
          createdAt: DateTime(2025, 6, 20 - i),
        ),
  ];

  @override
  Future<ListPage<Plan>> fetchPlansPage({
    String query = '',
    String? patientId,
    int page = 0,
    int pageSize = 50,
  }) async {
    asked.add((query: query, page: page));
    if (page == 1) {
      await holdSecondPage?.future;
      if (secondPageFails) {
        throw Exception('SocketException: Failed host lookup');
      }
    }
    return await super.fetchPlansPage(
      query: query,
      patientId: patientId,
      page: page,
      pageSize: pageSize,
    );
  }
}

/// The plans screen over [repo], two plans a page.
Future<void> _open(WidgetTester tester, FakePlanRepository repo) async {
  setWindow(tester, phone);
  setLook(tester);
  await tester.pumpWidget(
    inkApp(
      home: const Scaffold(body: PlansScreen()),
      overrides: [
        planRepositoryProvider.overrideWithValue(repo),
        listPageSizeProvider.overrideWithValue(2),
      ],
    ),
  );
  await settleInk(tester);
}

Future<void> _showMore(WidgetTester tester) async {
  await tester.ensureVisible(find.text('عرض المزيد'));
  await tester.tap(find.text('عرض المزيد'));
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
    final name = container.read(planPageProvider).requireValue.items.first;
    final plans = find.descendant(
      of: find.byType(PlansScreen),
      matching: find.text(name.patientName),
    );
    expect(plans, findsWidgets);
    expect(find.text('تعذّر تحديث الخطط'), findsNothing);

    repo.offline = true;
    await expectLater(
      container.read(planPageProvider.notifier).refresh(),
      throwsException,
    );
    await settleInk(tester);

    expect(plans, findsWidgets, reason: 'stale list kept');
    expect(find.text('تعذّر تحديث الخطط'), findsOneWidget);

    repo.offline = false;
    await tester.tap(find.text('إعادة المحاولة'));
    await settleInk(tester);
    expect(find.text('تعذّر تحديث الخطط'), findsNothing);
    expect(plans, findsWidgets);
  });

  testWidgets('the first page shows; "show more" appends the next', (
    tester,
  ) async {
    await _open(tester, _FivePlans());
    expect(find.text('مريض 0'), findsOneWidget);
    expect(find.text('مريض 1'), findsOneWidget);
    expect(find.text('مريض 2'), findsNothing, reason: 'not loaded yet');
    expect(find.text('5 خطط'), findsOneWidget, reason: 'the server total');

    await _showMore(tester);
    await settleInk(tester);

    for (final i in [0, 1, 2, 3]) {
      expect(find.text('مريض $i'), findsOneWidget);
    }
    expect(find.text('مريض 4'), findsNothing);
  });

  testWidgets('the search is asked of the server: it finds a plan not '
      'loaded yet', (tester) async {
    final repo = _FivePlans();
    await _open(tester, repo);
    expect(find.text('مريض 4'), findsNothing);

    await tester.enterText(find.byType(TextField), 'مريض 4');
    await settleInk(tester);

    expect(repo.asked.last, (query: 'مريض 4', page: 0));
    expect(find.text('مريض 4'), findsWidgets);
    expect(find.text('مريض 0'), findsNothing);
  });

  testWidgets('a page that lands after the search changed is dropped', (
    tester,
  ) async {
    final repo = _FivePlans()..holdSecondPage = Completer<void>();
    await _open(tester, repo);

    await _showMore(tester);
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'مريض 0');
    await settleInk(tester);
    expect(find.text('مريض 1'), findsNothing, reason: 'the new search');

    repo.holdSecondPage!.complete();
    await settleInk(tester);

    expect(find.text('مريض 0'), findsWidgets);
    for (final i in [1, 2, 3]) {
      expect(
        find.text('مريض $i'),
        findsNothing,
        reason: 'page 1 of the old search is not appended',
      );
    }
  });

  testWidgets('no plans at all is not the same as no match', (tester) async {
    await _open(tester, _FivePlans(none: true));
    expect(find.text('لا خطط بعد.'), findsOneWidget);

    await _open(tester, _FivePlans());
    await tester.enterText(find.byType(TextField), 'غير موجود');
    await settleInk(tester);
    expect(find.text('لا نتائج لـ «غير موجود».'), findsOneWidget);
    expect(find.text('لا خطط بعد.'), findsNothing);

    await tester.tap(find.text('مسح البحث'));
    await settleInk(tester);
    expect(find.text('مريض 0'), findsOneWidget);
  });

  testWidgets('a next page that fails is said, and the list stays', (
    tester,
  ) async {
    final repo = _FivePlans()..secondPageFails = true;
    await _open(tester, repo);

    await _showMore(tester);
    await settleInk(tester);

    expect(find.textContaining('تعذّر تحميل المزيد.'), findsOneWidget);
    expect(find.text('مريض 0'), findsOneWidget);
    expect(find.text('مريض 1'), findsOneWidget);

    repo.secondPageFails = false;
    await _showMore(tester);
    await settleInk(tester);
    expect(find.text('مريض 2'), findsOneWidget, reason: 'can try again');
  });
}
