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
    _apply((current) => [created, ...current]);
  }

  Future<void> updateItem(FoodListItem item) async {
    final updated = await _repository.update(item);
    _apply(
      (current) => [
        for (final x in current)
          if (x.id == updated.id) updated else x,
      ],
    );
  }

  Future<void> delete(String id) async {
    await _repository.delete(id);
    _apply((current) => current.where((x) => x.id != id).toList());
  }

  /// Applies a saved change to the loaded list. With no list loaded (the
  /// first fetch failed or is still running) there is nothing to patch:
  /// the list is fetched again, so it never shows the changed row as if
  /// it were all there is.
  void _apply(List<FoodListItem> Function(List<FoodListItem>) change) {
    final current = state.valueOrNull;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    state = AsyncData(change(current));
  }
}
