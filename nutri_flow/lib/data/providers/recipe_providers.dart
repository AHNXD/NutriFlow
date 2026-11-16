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
    state = AsyncData([created, ...state.valueOrNull ?? []]);
    return created;
  }

  Future<Recipe> updateRecipe(Recipe recipe) async {
    final updated = await _repository.update(recipe);
    final current = state.valueOrNull ?? [];
    state = AsyncData([
      for (final r in current)
        if (r.id == updated.id) updated else r,
    ]);
    return updated;
  }

  Future<void> deleteRecipe(String id) async {
    await _repository.delete(id);
    final current = state.valueOrNull ?? [];
    state = AsyncData(current.where((r) => r.id != id).toList());
  }

  Future<String> uploadImage({
    required String recipeId,
    required Uint8List bytes,
  }) {
    return _repository.uploadImage(recipeId: recipeId, bytes: bytes);
  }
}
