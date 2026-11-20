import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/day_meal.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_day.dart';
import 'package:nutri_flow/core/models/plan_meal.dart';
import 'package:nutri_flow/core/models/plan_style.dart';
import 'package:nutri_flow/core/models/plan_supplement.dart';
import 'package:nutri_flow/data/providers/paged_list.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/data/repositories/plan_repository.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/services/supabase_client.dart';

final planRepositoryProvider = Provider<PlanRepository>((ref) {
  return PlanRepository(ref.watch(supabaseClientProvider));
});

/// The plans list's search text (the patient's name).
final planPageQueryProvider = StateProvider<String>((ref) => '');

/// The plans list, paged on the server (`list_plans`), newest first: the
/// first page for the current search, more on [PagedListLoader.loadMore].
final AutoDisposeAsyncNotifierProvider<PlanPageNotifier, PagedList<Plan>>
planPageProvider =
    AsyncNotifierProvider.autoDispose<PlanPageNotifier, PagedList<Plan>>(
      PlanPageNotifier.new,
    );

class PlanPageNotifier extends AutoDisposeAsyncNotifier<PagedList<Plan>>
    with PagedListLoader<Plan> {
  @override
  Future<PagedList<Plan>> build() {
    ref
      ..watch(planRepositoryProvider)
      ..watch(planPageQueryProvider);
    return firstPage();
  }

  @override
  Future<({List<Plan> items, int total})> fetchPage(int page) async {
    final result = await ref
        .read(planRepositoryProvider)
        .fetchPlansPage(
          query: ref.read(planPageQueryProvider),
          page: page,
          pageSize: ref.read(listPageSizeProvider),
        );
    return (items: result.items, total: result.total);
  }

  @override
  String idOf(Plan item) => item.id;

  /// Reloads from the first page. The rows shown stay until it arrives;
  /// throws when it failed (the list then carries the error).
  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }
}

/// The plans made on or after a day, newest first, with the count of all
/// plans. What the home screen shows (running today, made today, the last
/// seven days) never reaches back further than a plan's longest length,
/// so it reads that window, not every plan ever made.
class RecentPlans {
  const RecentPlans(this.plans, this.total);
  final List<Plan> plans;

  /// Every plan, of any age.
  final int total;
}

/// The longest plan the app makes (supabase list_pages: 1 to 31 days).
const longestPlanDays = 31;

/// Plans made on or after the given local day, read a server page at a
/// time until the pages reach older plans.
final AutoDisposeFutureProviderFamily<RecentPlans, DateTime>
recentPlansProvider = FutureProvider.autoDispose.family<RecentPlans, DateTime>((
  ref,
  since,
) async {
  final repository = ref.watch(planRepositoryProvider);
  final plans = <Plan>[];
  var total = 0;
  for (var page = 0; ; page++) {
    final next = await repository.fetchPlansPage(page: page, pageSize: 100);
    if (page == 0) total = next.total;
    var older = false;
    for (final p in next.items) {
      final made = p.createdAt?.toLocal();
      if (made != null && made.isBefore(since)) {
        older = true;
      } else {
        plans.add(p);
      }
    }
    if (older || next.items.isEmpty || !next.hasMoreAfter((page + 1) * 100)) {
      break;
    }
  }
  return RecentPlans(plans, total);
});

/// Plans to copy days from: the newest page, never the whole history.
final AutoDisposeFutureProvider<List<Plan>> templatePlansProvider =
    FutureProvider.autoDispose<List<Plan>>((ref) async {
      final page = await ref
          .watch(planRepositoryProvider)
          .fetchPlansPage(pageSize: ref.watch(listPageSizeProvider));
      return page.items;
    });

/// Which patient [patientPlansProvider] reads: their id, and their name for
/// a plan saved without a link.
typedef PatientPlansKey = ({String id, String name});

/// One patient's plans, newest first: every plan linked to them (a
/// patient's own history, about one a week), plus any plan saved without
/// a link under their exact name (the legacy UI did that; joinPatients
/// attaches those). The unlinked ones are looked for among the newest
/// hundred plans matching the name, so a common name cannot pull in
/// every other patient's plans.
final AutoDisposeFutureProviderFamily<List<Plan>, PatientPlansKey>
patientPlansProvider = FutureProvider.autoDispose
    .family<List<Plan>, PatientPlansKey>((ref, key) async {
      final repository = ref.watch(planRepositoryProvider);
      final plans = <Plan>[];
      for (var page = 0; ; page++) {
        final next = await repository.fetchPlansPage(
          patientId: key.id,
          page: page,
          pageSize: 100,
        );
        plans.addAll(next.items);
        if (next.items.isEmpty || !next.hasMoreAfter(plans.length)) break;
      }
      final name = key.name.trim();
      if (name.isNotEmpty) {
        final named = await repository.fetchPlansPage(
          query: name,
          pageSize: 100,
        );
        plans.addAll(named.items.where((p) => p.patientId == null));
      }
      return plans;
    });

/// Creates and deletes plans, then has every list that shows plans (or
/// patients' plan summaries) read again.
final planWriterProvider = Provider<PlanWriter>(PlanWriter.new);

class PlanWriter {
  PlanWriter(this._ref);
  final Ref<Object?> _ref;

  PlanRepository get _repository => _ref.read(planRepositoryProvider);

  Future<Plan> create(Plan plan) async {
    final created = await _repository.createPlan(plan);
    _changed();
    return created;
  }

  Future<void> delete(String id) async {
    await _repository.deletePlan(id);
    _changed();
  }

  void _changed() {
    _ref
      ..invalidate(planPageProvider)
      ..invalidate(recentPlansProvider)
      ..invalidate(templatePlansProvider)
      ..invalidate(patientPlansProvider);
    patientPagesChanged(_ref);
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

/// One plan, held while a screen shows it. Dropped when the last one
/// closes: a plan opened again is read again, so it never sends back ids
/// that the library has since deleted (a drink, a recipe, a supplement).
final AutoDisposeAsyncNotifierProviderFamily<
  PlanDetailNotifier,
  PlanDetailState,
  String
>
planDetailProvider = AsyncNotifierProvider.autoDispose
    .family<PlanDetailNotifier, PlanDetailState, String>(
      PlanDetailNotifier.new,
    );

class PlanDetailNotifier
    extends AutoDisposeFamilyAsyncNotifier<PlanDetailState, String> {
  /// Taken at build: an Undo can still save after the plan's screen (and
  /// with it this provider) is gone.
  late PlanRepository _repository;
  String get _planId => arg;

  @override
  Future<PlanDetailState> build(String arg) {
    _repository = ref.read(planRepositoryProvider);
    return _load();
  }

  /// The plan and everything on it. The days come with their dishes,
  /// foods and blocks in one request, not three per day: a 30-day plan
  /// opened in about a hundred sequential round trips.
  Future<PlanDetailState> _load() async {
    final plan = await _repository.fetchPlanById(_planId);
    final days = await _repository.fetchPlanDaysWithContent(_planId);
    final drinkIds = await _repository.fetchPlanDrinkIds(_planId);
    final supplements = await _repository.fetchPlanSupplements(_planId);
    final foodListIds = await _repository.fetchPlanFoodListIds(_planId);
    return PlanDetailState(
      plan: plan,
      days: days,
      drinkIds: drinkIds,
      supplements: supplements,
      foodListIds: foodListIds,
    );
  }

  /// Saves the allowed/forbidden selection. [allIds] is every bank id the
  /// selection covers, which is what keeps the write scoped: anything in
  /// it not in [selected] is removed, and ids outside it are untouched.
  Future<void> setFoodLists({
    required List<String> selected,
    required List<String> allIds,
  }) async {
    final removeIds = allIds.where((id) => !selected.contains(id)).toList();
    await _repository.setPlanFoodLists(_planId, selected, removeIds);

    final current = state.valueOrNull;
    if (current == null) return;
    final kept = current.foodListIds
        .where((id) => !allIds.contains(id))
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

  Future<void> updatePlanStyle(PlanStyle style) async {
    final updated = await _repository.updatePlanStyle(_planId, style);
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

  /// Adds or updates a dish; returns it as stored.
  Future<PlanMeal> saveMeal(PlanMeal meal) async {
    final saved = meal.id.isEmpty || meal.id.startsWith('new-')
        ? await _repository.createMeal(meal)
        : await _repository.updateMeal(meal);
    final current = state.valueOrNull;
    if (current == null) return saved;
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
    await _learnBlock(meal.planDayId, saved.dayMealId);
    return saved;
  }

  /// A dish or food saved without a block joins the first block of its
  /// type, which the server makes when the day has none (every snack was
  /// deleted). That block is read back: otherwise the dish shows in no
  /// block, and the day's order (which must list every block) can no
  /// longer be saved.
  Future<void> _learnBlock(String dayId, String? blockId) async {
    final day = _day(dayId);
    if (blockId == null || day == null) return;
    if (day.blocks.any((b) => b.id == blockId)) return;
    try {
      final blocks = await _repository.fetchBlocksForDay(dayId);
      _updateDay(dayId, (d) => d.copyWith(blocks: blocks));
    } on Exception catch (e, s) {
      // The dish is saved; only the screen is behind. Read it all again.
      debugLog('plan: reading a new block failed: $e\n$s');
      ref.invalidateSelf();
    }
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

  /// Per day: the last block-order save, which the next one waits for,
  /// so the server stores them in the order they were made.
  final _orderSaves = <String, Future<void>>{};

  /// Per day with order saves running: how many, and the order last
  /// known to be stored.
  final _ordersRunning = <String, int>{};
  final _storedOrder = <String, List<String>>{};

  /// Moves the day's blocks into [ids]' order: shown at once, saved in one
  /// call after any earlier save of that day. When the last running save
  /// ends, the screen shows what is stored: a failed save is put back to
  /// the order last saved, not to a snapshot that a later move replaced.
  Future<void> reorderBlocks(String dayId, List<String> ids) async {
    final day = _day(dayId);
    if (day == null) return;
    final running = _ordersRunning[dayId] ?? 0;
    if (running == 0) {
      _storedOrder[dayId] = [for (final b in day.orderedBlocks) b.id];
    }
    _ordersRunning[dayId] = running + 1;
    _showOrder(dayId, ids);
    final previous = _orderSaves[dayId];
    final done = Completer<void>();
    _orderSaves[dayId] = done.future;
    var saved = false;
    try {
      if (previous != null) await previous;
      await _repository.setBlockOrder(dayId, ids);
      saved = true;
      _storedOrder[dayId] = ids;
    } finally {
      done.complete();
      if (identical(_orderSaves[dayId], done.future)) {
        unawaited(_orderSaves.remove(dayId));
      }
      final left = _ordersRunning[dayId]! - 1;
      if (left > 0) {
        _ordersRunning[dayId] = left;
      } else {
        _ordersRunning.remove(dayId);
        final stored = _storedOrder.remove(dayId);
        // The error itself goes on to the caller.
        if (!saved && stored != null) _showOrder(dayId, stored);
      }
    }
  }

  /// Shows the day's blocks in [ids]' order; any block not listed (made
  /// since) goes after, in its current order.
  void _showOrder(String dayId, List<String> ids) => _updateDay(dayId, (d) {
    final all = [
      ...ids,
      for (final b in d.orderedBlocks)
        if (!ids.contains(b.id)) b.id,
    ];
    return d.copyWith(
      blocks: [
        for (final b in d.blocks) b.copyWith(position: all.indexOf(b.id)),
      ],
    );
  });

  /// A new snack at [index] in the day's order. Made at the end of the day
  /// and then moved; if the move cannot be saved, the snack is taken away
  /// again, so the failure leaves nothing behind (and a retry makes one).
  Future<DayMeal> addSnack(String dayId, int index, {String? title}) async {
    final day = _day(dayId);
    if (day == null) throw StateError('no such day');
    final created = await _repository.createBlock(
      DayMeal(
        id: '',
        planDayId: dayId,
        mealType: MealType.snack,
        title: title,
        position: _nextPosition(day),
      ),
    );
    _updateDay(dayId, (d) => d.copyWith(blocks: [...d.blocks, created]));
    final others = [
      for (final b in _day(dayId)?.orderedBlocks ?? const <DayMeal>[])
        if (b.id != created.id) b.id,
    ];
    final ordered = others..insert(index.clamp(0, others.length), created.id);
    try {
      await reorderBlocks(dayId, ordered);
    } on Exception {
      try {
        await _repository.deleteBlock(created.id);
        _updateDay(
          dayId,
          (d) => d.copyWith(
            blocks: [
              for (final b in d.blocks)
                if (b.id != created.id) b,
            ],
          ),
        );
      } on Exception catch (e, s) {
        // It stays, at the end of the day, where it is stored.
        debugLog('plan: removing an unplaced snack failed: $e\n$s');
      }
      rethrow;
    }
    return created;
  }

  static int _nextPosition(PlanDay day) =>
      day.blocks.fold(-1, (m, b) => max(m, b.position)) + 1;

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
  /// that [to] lacks. [to] then takes [from]'s order (its own extra
  /// blocks after) and the names of [from]'s snacks where its own have
  /// none, so the copy reads and prints as the original.
  Future<Map<String, String>> matchBlocks(PlanDay from, PlanDay to) async {
    final target = _day(to.id) ?? to;
    final byType = <MealType, List<DayMeal>>{};
    for (final b in target.orderedBlocks) {
      byType.putIfAbsent(b.mealType, () => []).add(b);
    }
    final seen = <MealType, int>{};
    final map = <String, String>{};
    var next = _nextPosition(target);
    for (final b in from.orderedBlocks) {
      final rank = seen[b.mealType] = (seen[b.mealType] ?? 0) + 1;
      final same = byType[b.mealType] ?? const <DayMeal>[];
      if (same.length >= rank) {
        final match = same[rank - 1];
        map[b.id] = match.id;
        if (b.title != null && match.title == null) {
          await renameBlock(to.id, match.id, b.title);
        }
      } else {
        final created = await _repository.createBlock(
          DayMeal(
            id: '',
            planDayId: to.id,
            mealType: b.mealType,
            title: b.title,
            position: next++,
          ),
        );
        _updateDay(to.id, (d) => d.copyWith(blocks: [...d.blocks, created]));
        map[b.id] = created.id;
      }
    }
    final now = _day(to.id);
    if (now != null && map.isNotEmpty) {
      final mapped = [for (final b in from.orderedBlocks) map[b.id]!];
      final order = [
        ...mapped,
        for (final b in now.orderedBlocks)
          if (!mapped.contains(b.id)) b.id,
      ];
      final current = [for (final b in now.orderedBlocks) b.id];
      if (order.join(',') != current.join(',')) {
        await reorderBlocks(to.id, order);
      }
    }
    return map;
  }

  /// Adds a food (its own snapshot) to a day's meal.
  Future<MealFoodItem> addFood(MealFoodItem item) async {
    final saved = await _repository.createFoodItem(item);
    _updateDay(item.planDayId, (d) => d.copyWith(foods: [...d.foods, saved]));
    await _learnBlock(item.planDayId, saved.dayMealId);
    return saved;
  }

  /// Saves a portion changed in place (its count, note or place).
  Future<MealFoodItem> updateFood(MealFoodItem item) async {
    final saved = await _repository.updateFoodItem(item);
    _updateDay(
      item.planDayId,
      (d) => d.copyWith(
        foods: [
          for (final f in d.foods)
            if (f.id == saved.id) saved else f,
        ],
      ),
    );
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
