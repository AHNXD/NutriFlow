import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/exchange_food.dart';

class ExchangeFoodService {
  ExchangeFoodService(this._client);
  final SupabaseClient _client;

  Future<List<ExchangeFood>> fetchAll() async {
    final rows = await _client
        .from('exchange_foods')
        .select()
        .order('name', ascending: true);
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
}
