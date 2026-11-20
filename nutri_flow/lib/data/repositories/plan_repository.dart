import 'package:nutri_flow/core/models/day_meal.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_day.dart';
import 'package:nutri_flow/core/models/plan_meal.dart';
import 'package:nutri_flow/core/models/plan_style.dart';
import 'package:nutri_flow/core/models/plan_supplement.dart';
import 'package:nutri_flow/data/repositories/list_page.dart';
import 'package:nutri_flow/data/repositories/whole_list.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A day with its dishes, bank foods and meal blocks, embedded over each
/// table's `plan_day_id` foreign key. The hints name the constraints so the
/// embed stays unambiguous (plan_meals and meal_food_items also point at
/// day_meals). Checked in NutriFlow-backend/tests/test_list_pages_db.py.
const _dayWithContent =
    '*,'
    'meals:plan_meals!plan_meals_plan_day_id_fkey(*),'
    'foods:meal_food_items!meal_food_items_plan_day_id_fkey(*),'
    'blocks:day_meals!day_meals_plan_day_id_fkey(*)';
const _dayWithoutBlocks =
    '*,'
    'meals:plan_meals!plan_meals_plan_day_id_fkey(*),'
    'foods:meal_food_items!meal_food_items_plan_day_id_fkey(*)';

/// PostgREST's answers for an embed or table the database does not have
/// (a database before the day_meals migration).
const _missingRelation = {'PGRST200', 'PGRST205', '42P01'};

class PlanRepository {
  PlanRepository(this._client);
  final SupabaseClient _client;

  /// Every plan, newest first, however many (read [wholeListChunk] at a
  /// time). Grows by about one per patient per week: prefer
  /// [fetchPlansPage] for lists.
  Future<List<Plan>> fetchPlans() async {
    final rows = await _client
        .from('plans')
        .select()
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .allRows();
    return [for (final r in rows) Plan.fromMap(r)];
  }

  /// One page of the caller's plans, newest first (`list_plans`). [query]
  /// matches the patient's name, Arabic-insensitive (folded on the server
  /// the same way as Fold.of); [patientId] narrows to one patient. At most
  /// 100 a page (enforced on the server).
  Future<ListPage<Plan>> fetchPlansPage({
    String query = '',
    String? patientId,
    int page = 0,
    int pageSize = 50,
  }) async {
    final rows = await _client.rpc<dynamic>(
      'list_plans',
      params: {
        'query': query.trim(),
        'patient': patientId,
        'page': page,
        'page_size': pageSize,
      },
    );
    return ListPage.fromRows(rows, (r) {
      final plan = r['plan'];
      return plan is Map<String, dynamic> && plan['id'] is String
          ? Plan.fromMap(plan)
          : null;
    });
  }

  /// Creates the plan row and seeds one `plan_days` row per day (1..duration).
  ///
  /// All or nothing: when the days cannot be added the plan row is removed
  /// again and the failure rethrown, so no plan without days is left
  /// behind (it would open with no day to edit and print empty).
  Future<Plan> createPlan(Plan plan) async {
    final row = await _client
        .from('plans')
        .insert(plan.toInsertMap())
        .select()
        .single();
    final created = Plan.fromMap(row);
    try {
      await _client.from('plan_days').insert([
        for (var day = 1; day <= created.durationDays; day++)
          {'plan_id': created.id, 'day_number': day},
      ]);
    } on Exception catch (e, s) {
      debugLog('plan ${created.id}: adding its days failed: $e\n$s');
      try {
        await deletePlan(created.id);
      } on Exception catch (undo) {
        debugLog('plan ${created.id}: removing it after that failed: $undo');
      }
      rethrow;
    }
    return created;
  }

  Future<void> deletePlan(String id) =>
      _client.from('plans').delete().eq('id', id);

  Future<Plan> fetchPlanById(String id) async {
    final row = await _client.from('plans').select().eq('id', id).single();
    return Plan.fromMap(row);
  }

  Future<Plan> updateTheme(String planId, String theme) async {
    final row = await _client
        .from('plans')
        .update({'theme': theme})
        .eq('id', planId)
        .select()
        .single();
    return Plan.fromMap(row);
  }

  /// Colour and design are stored separately (`theme` / `pdf_layout`) and can
  /// be changed independently, so they get an update each.
  Future<Plan> updatePdfLayout(String planId, String layout) async {
    final row = await _client
        .from('plans')
        .update({'pdf_layout': layout})
        .eq('id', planId)
        .select()
        .single();
    return Plan.fromMap(row);
  }

  /// What Add does in the builder and how the PDF lays out a day. Changes
  /// nothing already in the plan.
  Future<Plan> updatePlanStyle(String planId, PlanStyle style) async {
    final row = await _client
        .from('plans')
        .update({'plan_style': style.value})
        .eq('id', planId)
        .select()
        .single();
    return Plan.fromMap(row);
  }

  /// Empty text clears it, restoring the PDF's default closing message.
  Future<Plan> updateClosingMessage(String planId, String? message) async {
    final value = (message == null || message.trim().isEmpty)
        ? null
        : message.trim();
    final row = await _client
        .from('plans')
        .update({'closing_message': value})
        .eq('id', planId)
        .select()
        .single();
    return Plan.fromMap(row);
  }

  // The signature is the callers' (PlanDetailNotifier); kept as is.
  // ignore: avoid_positional_boolean_parameters
  Future<Plan> updateLogoWatermark(String planId, bool enabled) async {
    final row = await _client
        .from('plans')
        .update({'logo_watermark': enabled})
        .eq('id', planId)
        .select()
        .single();
    return Plan.fromMap(row);
  }

  Future<List<PlanDay>> fetchPlanDays(String planId) async {
    final rows = await _client
        .from('plan_days')
        .select()
        .eq('plan_id', planId)
        // postgrest-dart's `order()` defaults to DESCENDING, so this
        // returned day 30 first and the day tabs opened on the last day.
        .order('day_number', ascending: true);
    return [for (final r in rows) PlanDay.fromMap(r)];
  }

  /// The plan's days, in order, each carrying its dishes, bank foods and
  /// meal blocks, in one request. Replaces calling [fetchMealsForDay],
  /// [fetchFoodsForDay] and [fetchBlocksForDay] for every day (three
  /// requests per day). On a database before the day_meals migration the
  /// days come without blocks, as [fetchBlocksForDay] answers there.
  Future<List<PlanDay>> fetchPlanDaysWithContent(String planId) async {
    try {
      return _daysWithContent(await _daysQuery(planId, _dayWithContent));
    } on PostgrestException catch (e) {
      if (!_missingRelation.contains(e.code)) rethrow;
      return _daysWithContent(await _daysQuery(planId, _dayWithoutBlocks));
    }
  }

  Future<List<Map<String, dynamic>>> _daysQuery(String planId, String select) =>
      _client
          .from('plan_days')
          .select(select)
          .eq('plan_id', planId)
          .order('day_number', ascending: true)
          // Ties broken by id, as the PDF orders them (app/plan_repository.py).
          .order('sort_order', ascending: true, referencedTable: 'meals')
          .order('id', ascending: true, referencedTable: 'meals')
          .order('sort_order', ascending: true, referencedTable: 'foods')
          .order('id', ascending: true, referencedTable: 'foods');

  static List<PlanDay> _daysWithContent(List<Map<String, dynamic>> rows) {
    final days = [
      for (final r in rows)
        PlanDay.fromMap(r).copyWith(
          meals: [for (final m in _embedded(r, 'meals')) PlanMeal.fromMap(m)],
          foods: [
            for (final f in _embedded(r, 'foods')) MealFoodItem.fromMap(f),
          ],
          blocks: [for (final b in _embedded(r, 'blocks')) DayMeal.fromMap(b)]
            ..sort((a, b) => a.position.compareTo(b.position)),
        ),
    ]..sort((a, b) => a.dayNumber.compareTo(b.dayNumber));
    return days;
  }

  /// The embedded rows under [key] that carry an id; none if absent.
  static List<Map<String, dynamic>> _embedded(
    Map<String, dynamic> row,
    String key,
  ) => [
    if (row[key] case final List<dynamic> list)
      for (final item in list)
        if (item is Map<String, dynamic> && item['id'] is String) item,
  ];

  Future<void> updatePlanDayMotivationalText(String dayId, String? text) =>
      _client
          .from('plan_days')
          .update({'motivational_text': text})
          .eq('id', dayId);

  Future<List<PlanMeal>> fetchMealsForDay(String planDayId) async {
    final rows = await _client
        .from('plan_meals')
        .select()
        .eq('plan_day_id', planDayId)
        // Same default applies here — meals were coming back reversed.
        .order('sort_order', ascending: true)
        .order('id', ascending: true);
    return [for (final r in rows) PlanMeal.fromMap(r)];
  }

  Future<PlanMeal> createMeal(PlanMeal meal) async {
    final row = await _client
        .from('plan_meals')
        .insert(meal.toInsertMap())
        .select()
        .single();
    return PlanMeal.fromMap(row);
  }

  Future<PlanMeal> updateMeal(PlanMeal meal) async {
    final row = await _client
        .from('plan_meals')
        .update(meal.toInsertMap())
        .eq('id', meal.id)
        .select()
        .single();
    return PlanMeal.fromMap(row);
  }

  Future<void> deleteMeal(String id) =>
      _client.from('plan_meals').delete().eq('id', id);

  Future<List<MealFoodItem>> fetchFoodsForDay(String planDayId) async {
    final rows = await _client
        .from('meal_food_items')
        .select()
        .eq('plan_day_id', planDayId)
        .order('sort_order', ascending: true)
        .order('id', ascending: true);
    return [for (final r in rows) MealFoodItem.fromMap(r)];
  }

  Future<MealFoodItem> createFoodItem(MealFoodItem item) async {
    final row = await _client
        .from('meal_food_items')
        .insert(item.toInsertMap())
        .select()
        .single();
    return MealFoodItem.fromMap(row);
  }

  /// Saves a portion changed in place (its count, note or place).
  Future<MealFoodItem> updateFoodItem(MealFoodItem item) async {
    final row = await _client
        .from('meal_food_items')
        .update(item.toUpdateMap())
        .eq('id', item.id)
        .select()
        .single();
    return MealFoodItem.fromMap(row);
  }

  /// The day's meal blocks in order; none on a database before the
  /// day_meals migration. Any other failure (offline, the request gate,
  /// a server error) is rethrown: an empty answer would show the day as
  /// having no meals and let the next edit act on that.
  Future<List<DayMeal>> fetchBlocksForDay(String planDayId) async {
    try {
      final rows = await _client
          .from('day_meals')
          .select()
          .eq('plan_day_id', planDayId)
          .order('position', ascending: true);
      return [for (final r in rows) DayMeal.fromMap(r)];
    } on PostgrestException catch (e) {
      if (!_missingRelation.contains(e.code)) rethrow;
      return const [];
    }
  }

  Future<DayMeal> createBlock(DayMeal block) async {
    final row = await _client
        .from('day_meals')
        .insert(block.toInsertMap())
        .select()
        .single();
    return DayMeal.fromMap(row);
  }

  Future<void> renameBlock(String id, String? title) =>
      _client.from('day_meals').update({'title': title}).eq('id', id);

  /// Deletes the block and the dishes and foods in it.
  Future<void> deleteBlock(String id) =>
      _client.from('day_meals').delete().eq('id', id);

  /// Saves a day's order in one call (every block, once).
  Future<void> setBlockOrder(String planDayId, List<String> ids) =>
      _client.rpc<dynamic>(
        'set_day_meal_order',
        params: {'day': planDayId, 'ids': ids},
      );

  /// Gives every other day of the plan this day's order and snack names.
  Future<void> applyOrderToAllDays(String planDayId) => _client.rpc<dynamic>(
    'apply_meal_order_to_all_days',
    params: {'day': planDayId},
  );

  Future<void> deleteFoodItem(String id) =>
      _client.from('meal_food_items').delete().eq('id', id);

  Future<List<String>> fetchPlanDrinkIds(String planId) async {
    final rows = await _client
        .from('plan_drinks')
        .select('drink_id')
        .eq('plan_id', planId);
    return [
      for (final r in rows)
        if (r['drink_id'] case final String id) id,
    ];
  }

  /// Replaces the full set of attached drinks for [planId] with [drinkIds].
  ///
  /// The new set is added first (rows already attached are left as they
  /// are), and only then are the drinks outside it removed. A failure part
  /// way leaves the plan with at least the drinks it had, never with none,
  /// as deleting everything first and inserting after did.
  Future<void> setPlanDrinks(String planId, List<String> drinkIds) async {
    final keep = drinkIds.toSet().toList();
    if (keep.isNotEmpty) {
      await _client.from('plan_drinks').upsert([
        for (final id in keep) {'plan_id': planId, 'drink_id': id},
      ], ignoreDuplicates: true);
    }
    var removal = _client.from('plan_drinks').delete().eq('plan_id', planId);
    if (keep.isNotEmpty) removal = removal.not('drink_id', 'in', keep);
    await removal;
  }

  Future<List<String>> fetchPlanFoodListIds(String planId) async {
    final rows = await _client
        .from('plan_food_lists')
        .select('food_list_id')
        .eq('plan_id', planId);
    return [
      for (final r in rows)
        if (r['food_list_id'] case final String id) id,
    ];
  }

  /// Replaces the plan's selection for one list type only.
  ///
  /// [removeIds] is scoped to the type being edited, so saving the allowed
  /// tab cannot wipe what was chosen on the forbidden tab — a plain
  /// delete-all-then-insert would.
  Future<void> setPlanFoodLists(
    String planId,
    List<String> keepIds,
    List<String> removeIds,
  ) async {
    if (removeIds.isNotEmpty) {
      await _client
          .from('plan_food_lists')
          .delete()
          .eq('plan_id', planId)
          .inFilter('food_list_id', removeIds);
    }
    if (keepIds.isEmpty) return;
    await _client.from('plan_food_lists').upsert([
      for (final id in keepIds) {'plan_id': planId, 'food_list_id': id},
    ]);
  }

  Future<List<PlanSupplement>> fetchPlanSupplements(String planId) async {
    final rows = await _client
        .from('plan_supplements')
        .select()
        .eq('plan_id', planId);
    return [for (final r in rows) PlanSupplement.fromMap(r)];
  }

  Future<PlanSupplement> createPlanSupplement(PlanSupplement s) async {
    final row = await _client
        .from('plan_supplements')
        .insert(s.toInsertMap())
        .select()
        .single();
    return PlanSupplement.fromMap(row);
  }

  Future<PlanSupplement> updatePlanSupplement(PlanSupplement s) async {
    final row = await _client
        .from('plan_supplements')
        .update(s.toInsertMap())
        .eq('id', s.id)
        .select()
        .single();
    return PlanSupplement.fromMap(row);
  }

  Future<void> deletePlanSupplement(String id) =>
      _client.from('plan_supplements').delete().eq('id', id);
}
