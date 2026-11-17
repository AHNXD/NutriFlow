import 'package:nutri_flow/core/models/food_list_item.dart';
import 'package:nutri_flow/data/repositories/whole_list.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FoodListRepository {
  FoodListRepository(this._client);
  final SupabaseClient _client;

  Future<List<FoodListItem>> fetchAll() async {
    final rows = await _client
        .from('food_lists')
        .select()
        .order('category', ascending: true)
        .order('id', ascending: true)
        .allRows();
    return [for (final r in rows) FoodListItem.fromMap(r)];
  }

  Future<FoodListItem> create(FoodListItem item) async {
    final row = await _client
        .from('food_lists')
        .insert(item.toInsertMap())
        .select()
        .single();
    return FoodListItem.fromMap(row);
  }

  Future<FoodListItem> update(FoodListItem item) async {
    final row = await _client
        .from('food_lists')
        .update(item.toInsertMap())
        .eq('id', item.id)
        .select()
        .single();
    return FoodListItem.fromMap(row);
  }

  Future<void> delete(String id) =>
      _client.from('food_lists').delete().eq('id', id);
}
