import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/recipe.dart';
import 'package:nutri_flow/data/providers/recipe_providers.dart';

import '../../support/fake_data.dart';
import 'offline_once.dart';

class _OfflineAtLaunch extends FakeRecipeRepository with OfflineOnce {
  _OfflineAtLaunch() : super(const FakeBehaviour());

  @override
  Future<List<Recipe>> fetchAll() async {
    failFirstRead();
    return await super.fetchAll();
  }
}

void main() {
  test(
    'a recipe added after a failed first load shows the whole bank',
    () async {
      final c = ProviderContainer(
        overrides: [
          recipeRepositoryProvider.overrideWithValue(_OfflineAtLaunch()),
        ],
      );
      addTearDown(c.dispose);
      final sub = c.listen(recipeListProvider, (_, _) {});
      addTearDown(sub.close);
      await expectLater(
        c.read(recipeListProvider.future),
        throwsA(isA<Offline>()),
      );

      final created = await c
          .read(recipeListProvider.notifier)
          .createRecipe(
            const Recipe(id: '', name: 'شوربة عدس', mealType: MealType.lunch),
          );

      final recipes = await c.read(recipeListProvider.future);
      expect(recipes, hasLength(sampleRecipes.length + 1));
      expect(recipes.map((r) => r.id), contains(created.id));
    },
  );
}
