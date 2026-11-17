import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/data/repositories/list_page.dart';
import 'package:nutri_flow/data/repositories/whole_list.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
    final rows = await q
        .order('name', ascending: true)
        .order('id', ascending: true)
        .allRows();
    return [for (final r in rows) ExchangeFood.fromMap(r)];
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
    final result = ListPage<ExchangeFood>.fromRows(
      rows,
      (r) => r['id'] is String ? ExchangeFood.fromMap(r) : null,
    );
    return FoodPage(result.items, result.total);
  }

  /// A private copy in the caller's bank; the same copy if saved before.
  Future<String> saveToMyBank(String foodId) async {
    final id = await _client.rpc<dynamic>(
      'save_food_to_my_bank',
      params: {'food': foodId},
    );
    if (id is! String) {
      // A failed call as callers already handle it, not an Error.
      throw const PostgrestException(
        message: 'save_food_to_my_bank returned no id',
      );
    }
    return id;
  }
}
