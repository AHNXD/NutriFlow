import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/helper_drink.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/data/providers/drink_supplement_providers.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/plan_builder/plan_sheets.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart'
    show FakeDrinkRepository, FakePlanRepository;

/// The bank no longer has drink d2 (deleted from the library).
class _D2Deleted extends FakeDrinkRepository {
  _D2Deleted() : super(const FakeBehaviour());

  @override
  Future<List<HelperDrink>> fetchAll() async => [
    for (final d in await super.fetchAll())
      if (d.id != 'd2') d,
  ];
}

/// As the database: a plan cannot list a drink the bank lacks.
class _DrinkMustExist extends FakePlanRepository {
  _DrinkMustExist() : super(const FakeBehaviour());

  @override
  Future<void> setPlanDrinks(String planId, List<String> drinkIds) async {
    if (drinkIds.contains('d2')) throw Exception('violates foreign key');
    await super.setPlanDrinks(planId, drinkIds);
  }
}

/// The plan list fails once (offline at launch), then loads.
class _PlansFailOnce extends FakePlanRepository {
  _PlansFailOnce() : super(const FakeBehaviour());

  var _failed = false;

  @override
  Future<List<Plan>> fetchPlans() async {
    if (!_failed) {
      _failed = true;
      throw Exception('SocketException: Failed host lookup');
    }
    return await super.fetchPlans();
  }
}

/// Opens [open] from a button, before anything has loaded the plan.
class _Opener extends StatelessWidget {
  const _Opener(this.open);

  final void Function(BuildContext context) open;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TextButton(
        onPressed: () => open(context),
        child: const Text('open'),
      ),
    ),
  );
}

bool _ticked(WidgetTester tester, String title) => tester
    .widget<CheckboxListTile>(
      find.ancestor(
        of: find.text(title),
        matching: find.byType(CheckboxListTile),
      ),
    )
    .value!;

void main() {
  setUpAll(loadInkFonts);

  testWidgets('drinks opened while the plan loads keep its drinks', (
    tester,
  ) async {
    setWindow(tester, phone);
    await tester.pumpWidget(
      inkApp(
        fakes: const FakeBehaviour(latency: Duration(milliseconds: 300)),
        home: _Opener(
          (context) =>
              unawaited(showDrinksSheet(context, planId: samplePlanId)),
        ),
      ),
    );
    await settleInk(tester);
    await tester.tap(find.text('open'));
    await tester.pump();
    await settleInk(tester);

    // The sample plan has d1 and d2; d3 is not chosen.
    expect(_ticked(tester, 'ماء بالليمون والنعناع'), isTrue);
    expect(_ticked(tester, 'شاي أخضر'), isTrue);
    expect(_ticked(tester, 'يانسون دافئ'), isFalse);
    expect(find.text('حفظ (2)'), findsOneWidget);
  });

  testWidgets('allowed and forbidden opened while the plan loads keep its '
      'items', (tester) async {
    setWindow(tester, phone);
    await tester.pumpWidget(
      inkApp(
        fakes: const FakeBehaviour(latency: Duration(milliseconds: 300)),
        home: _Opener(
          (context) =>
              unawaited(showFoodListsSheet(context, planId: samplePlanId)),
        ),
      ),
    );
    await settleInk(tester);
    await tester.tap(find.text('open'));
    await tester.pump();
    await settleInk(tester);

    // f1 and f2 are allowed items chosen in the sample plan.
    expect(find.textContaining('المختار 2 من'), findsOneWidget);
  });

  testWidgets('a drink deleted from the bank does not block saving', (
    tester,
  ) async {
    setWindow(tester, phone);
    final plans = _DrinkMustExist();
    await tester.pumpWidget(
      inkApp(
        overrides: [
          planRepositoryProvider.overrideWithValue(plans),
          helperDrinkRepositoryProvider.overrideWithValue(_D2Deleted()),
        ],
        home: _Opener(
          (context) =>
              unawaited(showDrinksSheet(context, planId: samplePlanId)),
        ),
      ),
    );
    await settleInk(tester);
    await tester.tap(find.text('open'));
    await settleInk(tester);

    expect(find.text('حفظ (1)'), findsOneWidget);
    await tester.tap(find.text('حفظ (1)'));
    await settleInk(tester);
    expect(await plans.fetchPlanDrinkIds(samplePlanId), ['d1']);
    expect(find.textContaining('تعذّر الحفظ'), findsNothing);
  });

  testWidgets('saving allowed and forbidden keeps the ticks on both tabs', (
    tester,
  ) async {
    setWindow(tester, phone);
    final plans = FakePlanRepository(const FakeBehaviour());
    await tester.pumpWidget(
      inkApp(
        overrides: [planRepositoryProvider.overrideWithValue(plans)],
        home: _Opener(
          (context) =>
              unawaited(showFoodListsSheet(context, planId: samplePlanId)),
        ),
      ),
    );
    await settleInk(tester);
    await tester.tap(find.text('open'));
    await settleInk(tester);

    // The plan has f1, f2 (allowed) and f4 (forbidden). Tick f3 on the
    // allowed tab, then f5 on the forbidden tab, and save once.
    await tester.tap(find.text('كل الخضار الورقية'));
    await settleInk(tester);
    await tester.tap(find.textContaining('ممنوع ('));
    await settleInk(tester);
    await tester.ensureVisible(find.text('البطاطا المقلية'));
    await settleInk(tester);
    await tester.tap(find.text('البطاطا المقلية'));
    await settleInk(tester);
    await tester.tap(find.textContaining('حفظ'));
    await settleInk(tester);

    expect(
      await plans.fetchPlanFoodListIds(samplePlanId),
      unorderedEquals(['f1', 'f2', 'f3', 'f4', 'f5']),
    );
  });

  testWidgets('templates whose list failed to load say so and retry', (
    tester,
  ) async {
    setWindow(tester, phone);
    await tester.pumpWidget(
      inkApp(
        overrides: [planRepositoryProvider.overrideWithValue(_PlansFailOnce())],
        home: _Opener(
          (context) => unawaited(
            showTemplateSheet(
              context,
              target: ProviderScope.containerOf(
                context,
              ).read(planDetailProvider(samplePlanId)).requireValue,
            ),
          ),
        ),
      ),
    );
    await settleInk(tester);
    // Loads the plan (the target) and the failing plan list.
    final container =
        ProviderScope.containerOf(tester.element(find.byType(MaterialApp)))
          ..listen(planDetailProvider(samplePlanId), (_, _) {})
          ..listen(templatePlansProvider, (_, _) {});
    await settleInk(tester);
    expect(container.read(templatePlansProvider).hasError, isTrue);

    await tester.tap(find.text('open'));
    await settleInk(tester);
    expect(find.text('لا خطط سابقة لتنسخ منها.'), findsNothing);

    await tester.tap(find.text('إعادة المحاولة'));
    await settleInk(tester);
    expect(find.text('محمد خالد'), findsOneWidget);
  });
}
