import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nutri_flow/core/models/recipe.dart';
import 'package:nutri_flow/data/repositories/recipe_repository.dart';
import 'package:nutri_flow/services/supabase_client.dart';

final recipeRepositoryProvider = Provider<RecipeRepository>((ref) {
  return RecipeRepository(ref.watch(supabaseClientProvider));
});

final recipeListProvider =
    AsyncNotifierProvider<RecipeListNotifier, List<Recipe>>(
      RecipeListNotifier.new,
    );

class RecipeListNotifier extends AsyncNotifier<List<Recipe>> {
  RecipeRepository get _repository => ref.read(recipeRepositoryProvider);

  @override
  Future<List<Recipe>> build() => _repository.fetchAll();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_repository.fetchAll);
  }

  Future<Recipe> createRecipe(Recipe recipe) async {
    final created = await _repository.create(recipe);
    _apply((current) => [created, ...current]);
    return created;
  }

  Future<Recipe> updateRecipe(Recipe recipe) async {
    final updated = await _repository.update(recipe);
    _apply(
      (current) => [
        for (final r in current)
          if (r.id == updated.id) updated else r,
      ],
    );
    return updated;
  }

  Future<void> deleteRecipe(String id) async {
    await _repository.delete(id);
    _apply((current) => current.where((r) => r.id != id).toList());
  }

  /// Applies a saved change to the loaded list. With no list loaded (the
  /// first fetch failed or is still running) there is nothing to patch:
  /// the list is fetched again, so it never shows the changed row as if
  /// it were all there is.
  void _apply(List<Recipe> Function(List<Recipe>) change) {
    final current = state.valueOrNull;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    state = AsyncData(change(current));
  }

  Future<String> uploadImage({
    required String recipeId,
    required Uint8List bytes,
  }) {
    return _repository.uploadImage(recipeId: recipeId, bytes: bytes);
  }
}
