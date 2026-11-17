import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/day_meal.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_day.dart';
import 'package:nutri_flow/core/models/plan_meal.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/data/repositories/plan_repository.dart';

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
