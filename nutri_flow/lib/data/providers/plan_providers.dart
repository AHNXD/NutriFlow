import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/day_meal.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_day.dart';
import 'package:nutri_flow/core/models/plan_meal.dart';
import 'package:nutri_flow/core/models/plan_supplement.dart';
import 'package:nutri_flow/data/repositories/plan_repository.dart';
import 'package:nutri_flow/services/supabase_client.dart';

final planRepositoryProvider = Provider<PlanRepository>((ref) {
  return PlanRepository(ref.watch(supabaseClientProvider));
});

final planListProvider = AsyncNotifierProvider<PlanListNotifier, List<Plan>>(
  PlanListNotifier.new,
);

class PlanListNotifier extends AsyncNotifier<List<Plan>> {
  PlanRepository get _repository => ref.read(planRepositoryProvider);

  @override
  Future<List<Plan>> build() => _repository.fetchPlans();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_repository.fetchPlans);
  }

  Future<Plan> create(Plan plan) async {
    final created = await _repository.createPlan(plan);
    _apply((current) => [created, ...current]);
    return created;
  }

  Future<void> delete(String id) async {
    await _repository.deletePlan(id);
    _apply((current) => current.where((p) => p.id != id).toList());
  }

  /// Applies a saved change to the loaded list. With no list loaded (the
  /// first fetch failed or is still running) there is nothing to patch:
  /// the list is fetched again, so it never shows the changed row as if
  /// it were all there is.
  void _apply(List<Plan> Function(List<Plan>) change) {
    final current = state.valueOrNull;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    state = AsyncData(change(current));
  }
}

/// Aggregate view-model for the plan detail / day-builder screen: the plan,
/// its days (each carrying its own meals), the attached helper-drink ids,
/// and the attached supplements.
class PlanDetailState {
  const PlanDetailState({
    required this.plan,
    required this.days,
    required this.drinkIds,
    required this.supplements,
    this.foodListIds = const [],
  });
  final Plan plan;
  final List<PlanDay> days;
  final List<String> drinkIds;
  final List<PlanSupplement> supplements;

  /// Ids from the shared `food_lists` bank that this plan prints. Empty
  /// means the allowed/forbidden pages are left out of the PDF entirely.
  final List<String> foodListIds;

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
  PlanRepository get _repository => ref.read(planRepositoryProvider);
  String get _planId => arg;

  @override
  Future<PlanDetailState> build(String arg) => _load();

  Future<PlanDetailState> _load() async {
    final plan = await _repository.fetchPlanById(_planId);
    final days = await _repository.fetchPlanDays(_planId);
    final withMeals = <PlanDay>[];
    for (final day in days) {
      final meals = await _repository.fetchMealsForDay(day.id);
      final foods = await _repository.fetchFoodsForDay(day.id);
      final blocks = await _repository.fetchBlocksForDay(day.id);
      withMeals.add(day.copyWith(meals: meals, foods: foods, blocks: blocks));
    }
    final drinkIds = await _repository.fetchPlanDrinkIds(_planId);
    final supplements = await _repository.fetchPlanSupplements(_planId);
    final foodListIds = await _repository.fetchPlanFoodListIds(_planId);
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
    await _repository.setPlanFoodLists(_planId, selected, removeIds);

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
    final updated = await _repository.updateTheme(_planId, theme);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(plan: updated));
  }

  Future<void> updatePdfLayout(String layout) async {
    final updated = await _repository.updatePdfLayout(_planId, layout);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(plan: updated));
  }

  // A toggle's value, passed straight from its onChanged(bool); the call
  // site (pdf_preview_screen) is outside this layer.
  // ignore: avoid_positional_boolean_parameters
  Future<void> updateLogoWatermark(bool enabled) async {
    final updated = await _repository.updateLogoWatermark(_planId, enabled);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(plan: updated));
  }

  Future<void> updateClosingMessage(String? message) async {
    final updated = await _repository.updateClosingMessage(_planId, message);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(plan: updated));
  }

  Future<void> setDayMotivationalText(String dayId, String? text) async {
    await _repository.updatePlanDayMotivationalText(dayId, text);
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
        ? await _repository.createMeal(meal)
        : await _repository.updateMeal(meal);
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
        days: [
          for (final d in current.days)
            if (d.id == dayId) change(d) else d,
        ],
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
      await _repository.setBlockOrder(dayId, ids);
    } on Object {
      // Whatever failed, the screen must not keep an order that was never
      // saved. The error itself goes on to the caller.
      _updateDay(dayId, (d) => d.copyWith(blocks: before));
      rethrow;
    }
  }

  /// A new snack at [index] in the day's order.
  Future<DayMeal> addSnack(String dayId, int index, {String? title}) async {
    final day = _day(dayId);
    if (day == null) throw StateError('no such day');
    final created = await _repository.createBlock(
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
    final trimmed = title?.trim();
    final clean = trimmed == null || trimmed.isEmpty ? null : trimmed;
    await _repository.renameBlock(blockId, clean);
    _updateDay(
      dayId,
      (d) => d.copyWith(
        blocks: [
          for (final b in d.blocks)
            if (b.id == blockId) b.copyWith(title: () => clean) else b,
        ],
      ),
    );
  }

  /// Removes a block with the dishes and foods in it.
  Future<void> deleteBlock(String dayId, String blockId) async {
    await _repository.deleteBlock(blockId);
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
    await _repository.applyOrderToAllDays(dayId);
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
        final created = await _repository.createBlock(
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
    final saved = await _repository.createFoodItem(item);
    _updateDay(item.planDayId, (d) => d.copyWith(foods: [...d.foods, saved]));
    return saved;
  }

  Future<void> removeFood(String planDayId, String itemId) async {
    await _repository.deleteFoodItem(itemId);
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
    await _repository.deleteMeal(mealId);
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
    await _repository.setPlanDrinks(_planId, drinkIds);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(drinkIds: drinkIds));
  }

  Future<void> addSupplement(PlanSupplement s) async {
    final created = await _repository.createPlanSupplement(s);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(supplements: [...current.supplements, created]),
    );
  }

  Future<void> updateSupplement(PlanSupplement s) async {
    final updated = await _repository.updatePlanSupplement(s);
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
    await _repository.deletePlanSupplement(id);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        supplements: current.supplements.where((s) => s.id != id).toList(),
      ),
    );
  }
}
