import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/meal_type.dart';
import '../models/plan.dart';
import '../models/day_meal.dart';
import '../models/meal_food_item.dart';
import '../models/plan_day.dart';
import '../models/plan_meal.dart';
import '../models/plan_supplement.dart';
import '../services/plan_service.dart';
import '../services/supabase_client_provider.dart';

final planServiceProvider = Provider<PlanService>((ref) {
  return PlanService(ref.watch(supabaseClientProvider));
});

final planListProvider = AsyncNotifierProvider<PlanListNotifier, List<Plan>>(
  PlanListNotifier.new,
);

class PlanListNotifier extends AsyncNotifier<List<Plan>> {
  PlanService get _service => ref.read(planServiceProvider);

  @override
  Future<List<Plan>> build() => _service.fetchPlans();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_service.fetchPlans);
  }

  Future<Plan> create(Plan plan) async {
    final created = await _service.createPlan(plan);
    state = AsyncData([created, ...state.valueOrNull ?? []]);
    return created;
  }

  Future<void> delete(String id) async {
    await _service.deletePlan(id);
    final current = state.valueOrNull ?? [];
    state = AsyncData(current.where((p) => p.id != id).toList());
  }
}

/// Aggregate view-model for the plan detail / day-builder screen: the plan,
/// its days (each carrying its own meals), the attached helper-drink ids,
/// and the attached supplements.
class PlanDetailState {
  final Plan plan;
  final List<PlanDay> days;
  final List<String> drinkIds;
  final List<PlanSupplement> supplements;

  /// Ids from the shared `food_lists` bank that this plan prints. Empty
  /// means the allowed/forbidden pages are left out of the PDF entirely.
  final List<String> foodListIds;

  const PlanDetailState({
    required this.plan,
    required this.days,
    required this.drinkIds,
    required this.supplements,
    this.foodListIds = const [],
  });

  PlanDetailState copyWith({
    Plan? plan,
    List<PlanDay>? days,
    List<String>? drinkIds,
    List<PlanSupplement>? supplements,
    List<String>? foodListIds,
  }) => PlanDetailState(
    plan: plan ?? this.plan,
    days: days ?? this.days,
    drinkIds: drinkIds ?? this.drinkIds,
    supplements: supplements ?? this.supplements,
    foodListIds: foodListIds ?? this.foodListIds,
  );
}

final planDetailProvider =
    AsyncNotifierProviderFamily<PlanDetailNotifier, PlanDetailState, String>(
      PlanDetailNotifier.new,
    );

class PlanDetailNotifier extends FamilyAsyncNotifier<PlanDetailState, String> {
  PlanService get _service => ref.read(planServiceProvider);
  String get _planId => arg;

  @override
  Future<PlanDetailState> build(String arg) => _load();

  Future<PlanDetailState> _load() async {
    final plan = await _service.fetchPlanById(_planId);
    final days = await _service.fetchPlanDays(_planId);
    final withMeals = <PlanDay>[];
    for (final day in days) {
      final meals = await _service.fetchMealsForDay(day.id);
      final foods = await _service.fetchFoodsForDay(day.id);
      final blocks = await _service.fetchBlocksForDay(day.id);
      withMeals.add(day.copyWith(meals: meals, foods: foods, blocks: blocks));
    }
    final drinkIds = await _service.fetchPlanDrinkIds(_planId);
    final supplements = await _service.fetchPlanSupplements(_planId);
    final foodListIds = await _service.fetchPlanFoodListIds(_planId);
    return PlanDetailState(
      plan: plan,
      days: withMeals,
      drinkIds: drinkIds,
      supplements: supplements,
      foodListIds: foodListIds,
    );
  }

  /// Saves the selection for one list type. [allIdsOfType] is every id in
  /// the bank for that type, which is what lets the write stay scoped —
  /// anything of this type not in [selected] is removed, and the other
  /// type's choices are untouched.
  Future<void> setFoodLists({
    required List<String> selected,
    required List<String> allIdsOfType,
  }) async {
    final removeIds = allIdsOfType
        .where((id) => !selected.contains(id))
        .toList();
    await _service.setPlanFoodLists(_planId, selected, removeIds);

    final current = state.valueOrNull;
    if (current == null) return;
    final kept = current.foodListIds
        .where((id) => !allIdsOfType.contains(id))
        .toList();
    state = AsyncData(current.copyWith(foodListIds: [...kept, ...selected]));
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_load);
  }

  Future<void> updateTheme(String theme) async {
    final updated = await _service.updateTheme(_planId, theme);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(plan: updated));
  }

  Future<void> updatePdfLayout(String layout) async {
    final updated = await _service.updatePdfLayout(_planId, layout);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(plan: updated));
  }

  Future<void> updateLogoWatermark(bool enabled) async {
    final updated = await _service.updateLogoWatermark(_planId, enabled);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(plan: updated));
  }

  Future<void> updateClosingMessage(String? message) async {
    final updated = await _service.updateClosingMessage(_planId, message);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(plan: updated));
  }

  Future<void> setDayMotivationalText(String dayId, String? text) async {
    await _service.updatePlanDayMotivationalText(dayId, text);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        days: [
          for (final d in current.days)
            if (d.id == dayId) d.copyWith(motivationalText: () => text) else d,
        ],
      ),
    );
  }

  Future<void> saveMeal(PlanMeal meal) async {
    final saved = meal.id.isEmpty || meal.id.startsWith('new-')
        ? await _service.createMeal(meal)
        : await _service.updateMeal(meal);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        days: [
          for (final d in current.days)
            if (d.id == meal.planDayId)
              d.copyWith(
                meals: [
                  for (final m in d.meals)
                    if (m.id == saved.id) saved else m,
                  if (!d.meals.any((m) => m.id == saved.id)) saved,
                ],
              )
            else
              d,
        ],
      ),
    );
  }

  void _updateDay(String dayId, PlanDay Function(PlanDay d) change) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        days: [for (final d in current.days) d.id == dayId ? change(d) : d],
      ),
    );
  }

  PlanDay? _day(String dayId) =>
      state.valueOrNull?.days.where((d) => d.id == dayId).firstOrNull;

  /// Moves the day's blocks into [ids]' order: shown at once, saved in one
  /// call, put back if the save fails.
  Future<void> reorderBlocks(String dayId, List<String> ids) async {
    final before = _day(dayId)?.blocks;
    if (before == null) return;
    _updateDay(
      dayId,
      (d) => d.copyWith(
        blocks: [
          for (final b in d.blocks) b.copyWith(position: ids.indexOf(b.id)),
        ],
      ),
    );
    try {
      await _service.setBlockOrder(dayId, ids);
    } catch (_) {
      _updateDay(dayId, (d) => d.copyWith(blocks: before));
      rethrow;
    }
  }

  /// A new snack at [index] in the day's order.
  Future<DayMeal> addSnack(String dayId, int index, {String? title}) async {
    final day = _day(dayId);
    if (day == null) throw StateError('no such day');
    final created = await _service.createBlock(
      DayMeal(
        id: '',
        planDayId: dayId,
        mealType: MealType.snack,
        title: title,
        position: day.blocks.length,
      ),
    );
    final ordered = day.orderedBlocks.map((b) => b.id).toList()
      ..insert(index.clamp(0, day.blocks.length), created.id);
    _updateDay(dayId, (d) => d.copyWith(blocks: [...d.blocks, created]));
    await reorderBlocks(dayId, ordered);
    return created;
  }

  Future<void> renameBlock(String dayId, String blockId, String? title) async {
    final clean = (title ?? '').trim().isEmpty ? null : title!.trim();
    await _service.renameBlock(blockId, clean);
    _updateDay(
      dayId,
      (d) => d.copyWith(
        blocks: [
          for (final b in d.blocks)
            b.id == blockId ? b.copyWith(title: () => clean) : b,
        ],
      ),
    );
  }

  /// Removes a block with the dishes and foods in it.
  Future<void> deleteBlock(String dayId, String blockId) async {
    await _service.deleteBlock(blockId);
    _updateDay(
      dayId,
      (d) => d.copyWith(
        blocks: [
          for (final b in d.blocks)
            if (b.id != blockId) b,
        ],
        meals: [
          for (final m in d.meals)
            if (m.dayMealId != blockId) m,
        ],
        foods: [
          for (final f in d.foods)
            if (f.dayMealId != blockId) f,
        ],
      ),
    );
  }

  /// Every other day takes this day's order and snack names.
  Future<void> applyOrderToAllDays(String dayId) async {
    await _service.applyOrderToAllDays(dayId);
    state = await AsyncValue.guard(_load);
  }

  /// For copying a day: each block of [from] mapped to [to]'s block of the
  /// same type and rank (the 2nd snack to the 2nd snack), creating any
  /// that [to] lacks.
  Future<Map<String, String>> matchBlocks(PlanDay from, PlanDay to) async {
    final target = _day(to.id) ?? to;
    final byType = <MealType, List<DayMeal>>{};
    for (final b in target.orderedBlocks) {
      byType.putIfAbsent(b.mealType, () => []).add(b);
    }
    final seen = <MealType, int>{};
    final map = <String, String>{};
    for (final b in from.orderedBlocks) {
      final rank = seen[b.mealType] = (seen[b.mealType] ?? 0) + 1;
      final same = byType[b.mealType] ?? const <DayMeal>[];
      if (same.length >= rank) {
        map[b.id] = same[rank - 1].id;
      } else {
        final created = await _service.createBlock(
          DayMeal(
            id: '',
            planDayId: to.id,
            mealType: b.mealType,
            title: b.title,
            position: b.position,
          ),
        );
        _updateDay(to.id, (d) => d.copyWith(blocks: [...d.blocks, created]));
        map[b.id] = created.id;
      }
    }
    return map;
  }

  /// Adds a food (its own snapshot) to a day's meal.
  Future<MealFoodItem> addFood(MealFoodItem item) async {
    final saved = await _service.createFoodItem(item);
    _updateDay(item.planDayId, (d) => d.copyWith(foods: [...d.foods, saved]));
    return saved;
  }

  Future<void> removeFood(String planDayId, String itemId) async {
    await _service.deleteFoodItem(itemId);
    _updateDay(
      planDayId,
      (d) => d.copyWith(
        foods: [
          for (final f in d.foods)
            if (f.id != itemId) f,
        ],
      ),
    );
  }

  Future<void> deleteMeal(String planDayId, String mealId) async {
    await _service.deleteMeal(mealId);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        days: [
          for (final d in current.days)
            if (d.id == planDayId)
              d.copyWith(meals: d.meals.where((m) => m.id != mealId).toList())
            else
              d,
        ],
      ),
    );
  }

  Future<void> setDrinks(List<String> drinkIds) async {
    await _service.setPlanDrinks(_planId, drinkIds);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(drinkIds: drinkIds));
  }

  Future<void> addSupplement(PlanSupplement s) async {
    final created = await _service.createPlanSupplement(s);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(supplements: [...current.supplements, created]),
    );
  }

  Future<void> updateSupplement(PlanSupplement s) async {
    final updated = await _service.updatePlanSupplement(s);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        supplements: [
          for (final x in current.supplements)
            if (x.id == updated.id) updated else x,
        ],
      ),
    );
  }

  Future<void> removeSupplement(String id) async {
    await _service.deletePlanSupplement(id);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        supplements: current.supplements.where((s) => s.id != id).toList(),
      ),
    );
  }
}
