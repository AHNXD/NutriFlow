import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/day_meal.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/plan_meal.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/plan_builder/plan_builder_screen.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart';

/// Deleting works; putting a meal back does not.
class _RestoreFails extends FakePlanRepository {
  _RestoreFails() : super(const FakeBehaviour());

  @override
  Future<PlanMeal> createMeal(PlanMeal meal) async =>
      throw Exception('SocketException: Failed host lookup');
}

/// Dish saves wait until the test lets them through.
class _SlowCopy extends FakePlanRepository {
  _SlowCopy() : super(const FakeBehaviour());

  final gate = Completer<void>();

  @override
  Future<PlanMeal> createMeal(PlanMeal meal) async {
    await gate.future;
    return await super.createMeal(meal);
  }
}

/// New blocks wait until the test lets them through.
class _SlowBlocks extends FakePlanRepository {
  _SlowBlocks() : super(const FakeBehaviour());

  final gate = Completer<void>();

  @override
  Future<DayMeal> createBlock(DayMeal block) async {
    await gate.future;
    return await super.createBlock(block);
  }
}

/// Plan deletes wait until the test lets them through.
class _SlowPlanDelete extends FakePlanRepository {
  _SlowPlanDelete() : super(const FakeBehaviour());

  final gate = Completer<void>();

  @override
  Future<void> deletePlan(String id) async {
    await gate.future;
    await super.deletePlan(id);
  }
}

/// A page that opens the builder, so the builder can be left again.
class _Opener extends StatelessWidget {
  const _Opener();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TextButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const PlanBuilderScreen(planId: samplePlanId),
          ),
        ),
        child: const Text('open'),
      ),
    ),
  );
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

void main() {
  setUpAll(loadInkFonts);

  testWidgets('a failed Undo of a deleted meal says so', (tester) async {
    setWindow(tester, const Size(430, 1600));
    await tester.pumpWidget(
      inkApp(
        home: const PlanBuilderScreen(planId: samplePlanId),
        overrides: [planRepositoryProvider.overrideWithValue(_RestoreFails())],
      ),
    );
    await settleInk(tester);

    // Day 1's breakfast (recipe r1).
    await tester.tap(find.byTooltip('خيارات بيض مسلوق مع خبز أسمر'));
    await settleInk(tester);
    await tester.tap(find.text('حذف الوجبة'));
    await settleInk(tester);
    expect(find.text('حُذفت بيض مسلوق مع خبز أسمر.'), findsOneWidget);

    await tester.tap(find.text('تراجع'));
    await settleInk(tester);
    expect(find.textContaining('تعذّر التراجع.'), findsOneWidget);
  });

  testWidgets('Undo of a removed food works after leaving the plan', (
    tester,
  ) async {
    setWindow(tester, const Size(430, 1600));
    await tester.pumpWidget(inkApp(home: const _Opener()));
    await settleInk(tester);
    await tester.tap(find.text('open'));
    await settleInk(tester);

    final container = _container(tester);
    final repo = container.read(planRepositoryProvider) as FakePlanRepository;
    await container
        .read(planDetailProvider(samplePlanId).notifier)
        .addFood(
          const MealFoodItem(
            id: '',
            planDayId: 'day-1',
            mealType: MealType.breakfast,
            name: 'خبز أسمر',
          ),
        );
    await settleInk(tester);

    await tester.tap(find.byTooltip('إزالة خبز أسمر'));
    await settleInk(tester);
    expect(repo.foodItems, isEmpty);

    // Leave the builder while the Undo is still on screen.
    Navigator.of(tester.element(find.byType(PlanBuilderScreen))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(PlanBuilderScreen), findsNothing);

    await tester.tap(find.text('تراجع'));
    await settleInk(tester);
    expect(tester.takeException(), isNull);
    expect(repo.foodItems.map((f) => f.name), ['خبز أسمر']);
  });

  testWidgets('a second tap on copy while it runs copies nothing twice', (
    tester,
  ) async {
    setWindow(tester, const Size(430, 1600));
    final repo = _SlowCopy();
    await tester.pumpWidget(
      inkApp(
        home: const PlanBuilderScreen(planId: samplePlanId),
        overrides: [planRepositoryProvider.overrideWithValue(repo)],
      ),
    );
    await settleInk(tester);

    final copy = find.textContaining('انسخ اليوم 1 إلى الأيام الفارغة');
    await tester.tap(copy);
    await tester.pump();
    await tester.tap(copy, warnIfMissed: false);
    await tester.pump();
    repo.gate.complete();
    await settleInk(tester);

    final day4 = await repo.fetchMealsForDay('day-4');
    final day1 = await repo.fetchMealsForDay('day-1');
    expect(day4, hasLength(day1.length));
  });

  testWidgets('a second tap on a new snack adds one snack', (tester) async {
    setWindow(tester, const Size(430, 1600));
    final repo = _SlowBlocks();
    await tester.pumpWidget(
      inkApp(
        home: const PlanBuilderScreen(planId: samplePlanId),
        overrides: [planRepositoryProvider.overrideWithValue(repo)],
      ),
    );
    await settleInk(tester);

    await tester.tap(find.text('سناك هنا').at(1));
    await tester.pump();
    await tester.tap(find.text('سناك هنا').at(1), warnIfMissed: false);
    await tester.pump();
    repo.gate.complete();
    await settleInk(tester);

    expect(await repo.fetchBlocksForDay('day-1'), hasLength(6));
    expect(find.textContaining('تعذّرت إضافة السناك'), findsNothing);
  });

  testWidgets('a removed food put back by Undo shows in its old place', (
    tester,
  ) async {
    setWindow(tester, const Size(430, 1600));
    await tester.pumpWidget(
      inkApp(home: const PlanBuilderScreen(planId: samplePlanId)),
    );
    await settleInk(tester);
    final n = _container(
      tester,
    ).read(planDetailProvider(samplePlanId).notifier);
    for (final (i, name) in ['تمر', 'لوز', 'جوز'].indexed) {
      await n.addFood(
        MealFoodItem(
          id: '',
          planDayId: 'day-1',
          mealType: MealType.breakfast,
          dayMealId: 'b-day-1-0',
          name: name,
          sortOrder: i,
        ),
      );
    }
    await settleInk(tester);

    await tester.tap(find.byTooltip('إزالة تمر'));
    await settleInk(tester);
    await tester.tap(find.text('تراجع'));
    await settleInk(tester);

    double y(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(y('تمر'), lessThan(y('لوز')));
    expect(y('لوز'), lessThan(y('جوز')));
  });

  testWidgets('leaving the plan while it is deleted does not close the page '
      'under it', (tester) async {
    setWindow(tester, const Size(430, 1600));
    final repo = _SlowPlanDelete();
    await tester.pumpWidget(
      inkApp(
        home: const _Opener(),
        overrides: [planRepositoryProvider.overrideWithValue(repo)],
      ),
    );
    await settleInk(tester);
    await tester.tap(find.text('open'));
    await settleInk(tester);

    await tester.tap(find.byTooltip('خيارات الخطة'));
    await settleInk(tester);
    await tester.tap(find.text('حذف الخطة'));
    await settleInk(tester);
    await tester.tap(find.text('حذف الخطة').last);
    await settleInk(tester);

    // Back, while the delete is still running.
    Navigator.of(tester.element(find.byType(PlanBuilderScreen))).pop();
    await settleInk(tester);
    repo.gate.complete();
    await settleInk(tester);

    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('a day of bank foods only counts as filled and can be copied', (
    tester,
  ) async {
    setWindow(tester, const Size(430, 1600));
    await tester.pumpWidget(
      inkApp(home: const PlanBuilderScreen(planId: samplePlanId)),
    );
    await settleInk(tester);
    final container = _container(tester);
    final notifier = container.read(planDetailProvider(samplePlanId).notifier);
    // No dishes anywhere; day 1 holds one food at breakfast.
    for (final d
        in container.read(planDetailProvider(samplePlanId)).requireValue.days) {
      for (final m in d.meals) {
        await notifier.deleteMeal(d.id, m.id);
      }
    }
    await notifier.addFood(
      const MealFoodItem(
        id: '',
        planDayId: 'day-1',
        mealType: MealType.breakfast,
        name: 'خبز أسمر',
      ),
    );
    await settleInk(tester);

    expect(
      find.textContaining('انسخ اليوم 1 إلى الأيام الفارغة'),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            (w.properties.label?.startsWith('اليوم 1: 1 من 5') ?? false),
      ),
      findsOneWidget,
    );

    await tester.tap(
      find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            (w.properties.label?.startsWith('اليوم 2،') ?? false),
      ),
    );
    await settleInk(tester);
    expect(find.text('كرّر وجبات اليوم 1'), findsOneWidget);
  });

  testWidgets('a deleted plan closes the builder', (tester) async {
    setWindow(tester, const Size(430, 1600));
    await tester.pumpWidget(inkApp(home: const _Opener()));
    await settleInk(tester);
    await tester.tap(find.text('open'));
    await settleInk(tester);

    await tester.tap(find.byTooltip('خيارات الخطة'));
    await settleInk(tester);
    await tester.tap(find.text('حذف الخطة'));
    await settleInk(tester);
    await tester.tap(find.text('حذف الخطة').last);
    await settleInk(tester);

    expect(find.byType(PlanBuilderScreen), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });
}
