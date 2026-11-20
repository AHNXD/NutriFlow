import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/day_meal.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_day.dart';
import 'package:nutri_flow/core/models/plan_meal.dart';
import 'package:nutri_flow/core/models/plan_style.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/data/repositories/list_page.dart';
import 'package:nutri_flow/data/repositories/plan_repository.dart';

import '../../support/fake_data.dart';
import 'offline_once.dart';

class _OfflineAtLaunch extends FakePlanRepository with OfflineOnce {
  _OfflineAtLaunch() : super(const FakeBehaviour());

  @override
  Future<ListPage<Plan>> fetchPlansPage({
    String query = '',
    String? patientId,
    int page = 0,
    int pageSize = 50,
  }) async {
    failFirstRead();
    return await super.fetchPlansPage(
      query: query,
      patientId: patientId,
      page: page,
      pageSize: pageSize,
    );
  }
}

/// Counts the reads the plan screen makes, and can refuse a block order.
class _Counting extends FakePlanRepository {
  _Counting() : super(const FakeBehaviour());

  int perDayReads = 0;
  int daysWithContent = 0;
  bool failOrder = false;

  @override
  Future<List<PlanMeal>> fetchMealsForDay(String planDayId) {
    perDayReads++;
    return super.fetchMealsForDay(planDayId);
  }

  @override
  Future<List<MealFoodItem>> fetchFoodsForDay(String planDayId) {
    perDayReads++;
    return super.fetchFoodsForDay(planDayId);
  }

  @override
  Future<List<DayMeal>> fetchBlocksForDay(String planDayId) {
    perDayReads++;
    return super.fetchBlocksForDay(planDayId);
  }

  @override
  Future<List<PlanDay>> fetchPlanDaysWithContent(String planId) {
    daysWithContent++;
    return super.fetchPlanDaysWithContent(planId);
  }

  @override
  Future<void> setBlockOrder(String planDayId, List<String> ids) async {
    if (failOrder) throw const Offline();
    await super.setBlockOrder(planDayId, ids);
  }
}

/// A block order save that waits for the test to answer it.
class _HeldOrders extends FakePlanRepository {
  _HeldOrders() : super(const FakeBehaviour());

  final calls = <(List<String>, Completer<void>)>[];

  @override
  Future<void> setBlockOrder(String planDayId, List<String> ids) async {
    final answer = Completer<void>();
    calls.add((ids, answer));
    await answer.future;
    await super.setBlockOrder(planDayId, ids);
  }
}

/// As the database trigger: a dish with no block, of a type the day has
/// no block for, gets a new block at the end of the day.
class _ServerMakesBlocks extends FakePlanRepository {
  _ServerMakesBlocks() : super(const FakeBehaviour());

  @override
  Future<PlanMeal> createMeal(PlanMeal meal) async {
    final created = await super.createMeal(meal);
    if (created.dayMealId != null) return created;
    final day = await fetchBlocksForDay(meal.planDayId);
    final block =
        day.where((b) => b.mealType == meal.mealType).firstOrNull ??
        await createBlock(
          DayMeal(
            id: '',
            planDayId: meal.planDayId,
            mealType: meal.mealType,
            position: day.length,
          ),
        );
    final attached = PlanMeal(
      id: created.id,
      planDayId: created.planDayId,
      mealType: created.mealType,
      recipeId: created.recipeId,
      customName: created.customName,
      dayMealId: block.id,
    );
    return await updateMeal(attached);
  }
}

List<String> _orderOf(PlanDay day) => [for (final b in day.orderedBlocks) b.id];

ProviderContainer _detail(PlanRepository repo) {
  final c = ProviderContainer(
    overrides: [planRepositoryProvider.overrideWithValue(repo)],
  );
  addTearDown(c.dispose);
  final sub = c.listen(planDetailProvider(samplePlanId), (_, _) {});
  addTearDown(sub.close);
  return c;
}

void main() {
  test(
    'a plan opens with one read for all its days, not three per day',
    () async {
      final repo = _Counting();
      final c = _detail(repo);

      final detail = await c.read(planDetailProvider(samplePlanId).future);

      expect(repo.perDayReads, 0);
      expect(repo.daysWithContent, 1);
      expect(detail.days.map((d) => d.dayNumber), [1, 2, 3, 4, 5, 6, 7]);
      final first = detail.days.first;
      expect(first.meals, hasLength(5));
      expect(first.blocks, hasLength(defaultDayMealTypes.length));
    },
  );

  test('a style change is stored and shown', () async {
    final repo = _Counting();
    final c = _detail(repo);
    await c.read(planDetailProvider(samplePlanId).future);

    await c
        .read(planDetailProvider(samplePlanId).notifier)
        .updatePlanStyle(PlanStyle.portions);

    expect(repo.plans.first.style, PlanStyle.portions);
    expect(
      c.read(planDetailProvider(samplePlanId)).requireValue.plan.style,
      PlanStyle.portions,
    );
  });

  test('a portion changed in place is stored and shown in its day', () async {
    final repo = _Counting();
    final c = _detail(repo);
    await c.read(planDetailProvider(samplePlanId).future);
    final notifier = c.read(planDetailProvider(samplePlanId).notifier);
    final added = await notifier.addFood(
      MealFoodItem.fromGroup(
        ExchangeGroup.vegetable,
        planDayId: 'day-2',
        mealType: MealType.lunch,
        portions: 1,
      ),
    );

    await notifier.updateFood(added.withPortions(2));

    expect(repo.foodItems.single.portions, 2);
    final day = c
        .read(planDetailProvider(samplePlanId))
        .requireValue
        .days
        .firstWhere((d) => d.id == 'day-2');
    expect(day.foods.single.portions, 2);
    expect(day.foods.single.exchangeGroup, ExchangeGroup.vegetable);
  });

  test('a block order that fails to save is put back', () async {
    final repo = _Counting()..failOrder = true;
    final c = _detail(repo);
    final detail = await c.read(planDetailProvider(samplePlanId).future);
    final day = detail.days.first;
    final before = [for (final b in day.orderedBlocks) b.id];

    await expectLater(
      c
          .read(planDetailProvider(samplePlanId).notifier)
          .reorderBlocks(day.id, before.reversed.toList()),
      throwsA(isA<Offline>()),
    );

    final after = c.read(planDetailProvider(samplePlanId)).requireValue;
    expect([for (final b in after.days.first.orderedBlocks) b.id], before);
  });

  test('a plan made after a failed first page shows in the list', () async {
    final repo = _OfflineAtLaunch();
    final c = ProviderContainer(
      overrides: [planRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(c.dispose);
    final sub = c.listen(planPageProvider, (_, _) {});
    addTearDown(sub.close);
    await expectLater(c.read(planPageProvider.future), throwsA(isA<Offline>()));
    final stored = (await repo.fetchPlans()).length;

    final created = await c
        .read(planWriterProvider)
        .create(
          const Plan(id: '', patientName: 'سارة', dietitianName: 'د. لينا'),
        );

    final plans = await c.read(planPageProvider.future);
    expect(plans.total, stored + 1);
    expect(plans.items.map((p) => p.id), contains(created.id));
  });

  test('a deleted plan leaves the list it was in', () async {
    final c = ProviderContainer(
      overrides: [
        planRepositoryProvider.overrideWithValue(
          FakePlanRepository(const FakeBehaviour()),
        ),
      ],
    );
    addTearDown(c.dispose);
    final sub = c.listen(planPageProvider, (_, _) {});
    addTearDown(sub.close);
    final before = await c.read(planPageProvider.future);

    await c.read(planWriterProvider).delete(samplePlanId);

    final after = await c.read(planPageProvider.future);
    expect(after.total, before.total - 1);
    expect(after.items.map((p) => p.id), isNot(contains(samplePlanId)));
  });

  test('a snack whose place cannot be saved is not left behind', () async {
    final repo = _Counting()..failOrder = true;
    final c = _detail(repo);
    final detail = await c.read(planDetailProvider(samplePlanId).future);
    final day = detail.days.first;

    await expectLater(
      c.read(planDetailProvider(samplePlanId).notifier).addSnack(day.id, 1),
      throwsA(isA<Offline>()),
    );

    final after = c.read(planDetailProvider(samplePlanId)).requireValue;
    expect(_orderOf(after.days.first), _orderOf(day));
    expect(await repo.fetchBlocksForDay(day.id), hasLength(day.blocks.length));
  });

  test('a block the server made for a dish shows with the dish', () async {
    final repo = _ServerMakesBlocks();
    final c = _detail(repo);
    final n = c.read(planDetailProvider(samplePlanId).notifier);
    var detail = await c.read(planDetailProvider(samplePlanId).future);
    final day = detail.days.first;
    final snack = day.blocks.singleWhere((b) => b.isSnack);
    await n.deleteBlock(day.id, snack.id);

    await n.saveMeal(
      PlanMeal(
        id: 'new-x',
        planDayId: day.id,
        mealType: MealType.snack,
        customName: 'تفاحة',
      ),
    );

    detail = c.read(planDetailProvider(samplePlanId)).requireValue;
    final now = detail.days.first;
    final dish = now.meals.singleWhere((m) => m.customName == 'تفاحة');
    expect(now.blocks.map((b) => b.id), contains(dish.dayMealId));
    // The day's order lists every stored block, so it can still be saved.
    expect(_orderOf(now).toSet(), {
      for (final b in await repo.fetchBlocksForDay(day.id)) b.id,
    });
  });

  group('two block moves in a row', () {
    late _HeldOrders repo;
    late ProviderContainer c;
    late PlanDetailNotifier n;
    late List<String> start;
    late List<String> first;
    late List<String> second;
    late String dayId;

    setUp(() async {
      repo = _HeldOrders();
      c = _detail(repo);
      n = c.read(planDetailProvider(samplePlanId).notifier);
      final day = (await c.read(
        planDetailProvider(samplePlanId).future,
      )).days.first;
      dayId = day.id;
      start = _orderOf(day);
      first = [start[1], start[0], ...start.skip(2)];
      second = [first.last, ...first.take(first.length - 1)];
    });

    List<String> shown() =>
        _orderOf(c.read(planDetailProvider(samplePlanId)).requireValue.days[0]);
    Future<List<String>> stored() async => [
      for (final b in await repo.fetchBlocksForDay(dayId)) b.id,
    ];

    test('are saved one after the other, in order', () async {
      final a = n.reorderBlocks(dayId, first);
      final b = n.reorderBlocks(dayId, second);
      await pumpEventQueue();
      expect(repo.calls, hasLength(1), reason: 'the 2nd waits for the 1st');
      repo.calls[0].$2.complete();
      await a;
      await pumpEventQueue();
      repo.calls[1].$2.complete();
      await b;
      expect(shown(), second);
      expect(await stored(), second);
    });

    test('both failing put back the saved order', () async {
      final a = n.reorderBlocks(dayId, first);
      final b = n.reorderBlocks(dayId, second);
      await pumpEventQueue();
      repo.calls[0].$2.completeError(const Offline());
      await expectLater(a, throwsA(isA<Offline>()));
      await pumpEventQueue();
      repo.calls[1].$2.completeError(const Offline());
      await expectLater(b, throwsA(isA<Offline>()));
      expect(shown(), start);
      expect(await stored(), start);
    });

    test('a failed first and a saved second keep the second', () async {
      final a = n.reorderBlocks(dayId, first);
      final b = n.reorderBlocks(dayId, second);
      await pumpEventQueue();
      repo.calls[0].$2.completeError(const Offline());
      await expectLater(a, throwsA(isA<Offline>()));
      await pumpEventQueue();
      repo.calls[1].$2.complete();
      await b;
      expect(shown(), second);
      expect(await stored(), second);
    });

    test('a saved first and a failed second keep the first', () async {
      final a = n.reorderBlocks(dayId, first);
      final b = n.reorderBlocks(dayId, second);
      await pumpEventQueue();
      repo.calls[0].$2.complete();
      await a;
      await pumpEventQueue();
      repo.calls[1].$2.completeError(const Offline());
      await expectLater(b, throwsA(isA<Offline>()));
      expect(shown(), first);
      expect(await stored(), first);
    });
  });

  test('a plan opened again is read again, not shown from before', () async {
    final repo = FakePlanRepository(const FakeBehaviour());
    final c = ProviderContainer(
      overrides: [planRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(c.dispose);
    var sub = c.listen(planDetailProvider(samplePlanId), (_, _) {});
    expect((await c.read(planDetailProvider(samplePlanId).future)).drinkIds, [
      'd1',
      'd2',
    ]);
    sub.close(); // the builder is left
    await pumpEventQueue();

    // Meanwhile the library deletes drink d2 (the database cascades).
    await repo.setPlanDrinks(samplePlanId, ['d1']);

    sub = c.listen(planDetailProvider(samplePlanId), (_, _) {});
    addTearDown(sub.close);
    expect((await c.read(planDetailProvider(samplePlanId).future)).drinkIds, [
      'd1',
    ]);
  });
}
