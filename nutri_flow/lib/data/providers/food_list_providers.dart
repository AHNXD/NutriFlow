import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nutri_flow/core/models/food_list_item.dart';
import 'package:nutri_flow/data/repositories/food_list_repository.dart';
import 'package:nutri_flow/services/supabase_client.dart';

final foodListRepositoryProvider = Provider<FoodListRepository>((ref) {
  return FoodListRepository(ref.watch(supabaseClientProvider));
});

final foodListProvider =
    AsyncNotifierProvider<FoodListNotifier, List<FoodListItem>>(
      FoodListNotifier.new,
    );

class FoodListNotifier extends AsyncNotifier<List<FoodListItem>> {
  FoodListRepository get _repository => ref.read(foodListRepositoryProvider);

  @override
  Future<List<FoodListItem>> build() => _repository.fetchAll();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_repository.fetchAll);
  }

  Future<void> create(FoodListItem item) async {
    final created = await _repository.create(item);
    state = AsyncData([created, ...state.valueOrNull ?? []]);
  }

  Future<void> updateItem(FoodListItem item) async {
    final updated = await _repository.update(item);
    final current = state.valueOrNull ?? [];
    state = AsyncData([
      for (final x in current)
        if (x.id == updated.id) updated else x,
    ]);
  }

  Future<void> delete(String id) async {
    await _repository.delete(id);
    final current = state.valueOrNull ?? [];
    state = AsyncData(current.where((x) => x.id != id).toList());
  }
}
