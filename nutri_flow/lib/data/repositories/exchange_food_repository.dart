import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:nutri_flow/core/models/exchange_food.dart';

/// Which foods a search covers.
enum FoodScope { public, mine, all }

/// What the search text matches: the food's name or its owner's name.
enum FoodSearchBy { food, owner }

class FoodPage {
  const FoodPage(this.items, this.total);
  final List<ExchangeFood> items;
  final int total;
}

class ExchangeFoodRepository {
  ExchangeFoodRepository(this._client);
  final SupabaseClient _client;

  /// The caller's own bank ("My bank").
  Future<List<ExchangeFood>> fetchAll() async {
    final uid = _client.auth.currentUser?.id;
    var q = _client.from('exchange_foods').select();
    if (uid != null) q = q.eq('owner_id', uid);
    final rows = await q.order('name', ascending: true);
    return (rows as List)
        .map((r) => ExchangeFood.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  Future<ExchangeFood> create(ExchangeFood food) async {
    final row = await _client
        .from('exchange_foods')
        .insert(food.toInsertMap())
        .select()
        .single();
    return ExchangeFood.fromMap(row);
  }

  Future<ExchangeFood> update(ExchangeFood food) async {
    final row = await _client
        .from('exchange_foods')
        .update(food.toInsertMap())
        .eq('id', food.id)
        .select()
        .single();
    return ExchangeFood.fromMap(row);
  }

  Future<void> delete(String id) =>
      _client.from('exchange_foods').delete().eq('id', id);

  /// Server-side search, Arabic-insensitive, paged (search_foods).
  Future<FoodPage> search({
    FoodScope scope = FoodScope.public,
    String query = '',
    FoodSearchBy by = FoodSearchBy.food,
    int page = 0,
    int pageSize = 40,
  }) async {
    final rows = await _client.rpc<dynamic>(
      'search_foods',
      params: {
        'scope': scope.name,
        'query': query.trim(),
        'by': by.name,
        'page': page,
        'page_size': pageSize,
      },
    );
    final list = [for (final r in rows as List) r as Map<String, dynamic>];
    return FoodPage([
      for (final r in list) ExchangeFood.fromMap(r),
    ], list.isEmpty ? 0 : (list.first['total'] as num).toInt());
  }

  /// A private copy in the caller's bank; the same copy if saved before.
  Future<String> saveToMyBank(String foodId) async =>
      await _client.rpc<dynamic>(
            'save_food_to_my_bank',
            params: {'food': foodId},
          )
          as String;
}
