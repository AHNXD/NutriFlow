import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_day.dart';
import 'package:nutri_flow/core/models/day_meal.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/plan_meal.dart';
import 'package:nutri_flow/core/models/plan_supplement.dart';

class PlanRepository {
  PlanRepository(this._client);
  final SupabaseClient _client;

  Future<List<Plan>> fetchPlans() async {
    final rows = await _client
        .from('plans')
        .select()
        .order('created_at', ascending: false);
    return (rows as List)
        .map((r) => Plan.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  /// Creates the plan row and seeds one `plan_days` row per day (1..duration).
  Future<Plan> createPlan(Plan plan) async {
    final row = await _client
        .from('plans')
        .insert(plan.toInsertMap())
        .select()
        .single();
    final created = Plan.fromMap(row);
    await _client.from('plan_days').insert([
      for (var day = 1; day <= created.durationDays; day++)
        {'plan_id': created.id, 'day_number': day},
    ]);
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
    return (rows as List)
        .map((r) => PlanDay.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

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
        .order('sort_order', ascending: true);
    return (rows as List)
        .map((r) => PlanMeal.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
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
        .order('sort_order', ascending: true);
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

  Future<List<DayMeal>> fetchBlocksForDay(String planDayId) async {
    try {
      final rows = await _client
          .from('day_meals')
          .select()
          .eq('plan_day_id', planDayId)
          .order('position', ascending: true);
      return [for (final r in rows) DayMeal.fromMap(r)];
    } on PostgrestException {
      return const []; // a database before the day_meals migration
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
    return (rows as List).map((r) => r['drink_id'] as String).toList();
  }

  /// Replaces the full set of attached drinks for [planId] with [drinkIds].
  Future<void> setPlanDrinks(String planId, List<String> drinkIds) async {
    await _client.from('plan_drinks').delete().eq('plan_id', planId);
    if (drinkIds.isEmpty) return;
    await _client.from('plan_drinks').insert([
      for (final id in drinkIds) {'plan_id': planId, 'drink_id': id},
    ]);
  }

  Future<List<String>> fetchPlanFoodListIds(String planId) async {
    final rows = await _client
        .from('plan_food_lists')
        .select('food_list_id')
        .eq('plan_id', planId);
    return (rows as List).map((r) => r['food_list_id'] as String).toList();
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
    return (rows as List)
        .map((r) => PlanSupplement.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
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
