import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/data/repositories/drink_supplement_repository.dart';
import 'package:nutri_flow/data/repositories/exchange_food_repository.dart';
import 'package:nutri_flow/data/repositories/food_list_repository.dart';
import 'package:nutri_flow/data/repositories/recipe_repository.dart';
import 'package:nutri_flow/data/repositories/tips_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fake_supabase.dart';

/// Every whole-list read of a clinic library, by table: the fetch, and
/// the order it must ask for (ending with the unique `id`, so pages
/// neither repeat nor skip a row).
final _libraries =
    <String, (Future<List<Object>> Function(SupabaseClient), String)>{
      'helper_drinks': (
        (c) => HelperDrinkRepository(c).fetchAll(),
        'created_at.desc.nullslast,id.desc.nullslast',
      ),
      'supplements': (
        (c) => SupplementRepository(c).fetchAll(),
        'created_at.desc.nullslast,id.desc.nullslast',
      ),
      'recipes': (
        (c) => RecipeRepository(c).fetchAll(),
        'created_at.desc.nullslast,id.desc.nullslast',
      ),
      'food_lists': (
        (c) => FoodListRepository(c).fetchAll(),
        'category.asc.nullslast,id.asc.nullslast',
      ),
      'tips': (
        (c) => TipsRepository(c).fetchTips(),
        'category.asc.nullslast,id.asc.nullslast',
      ),
      'motivational_messages': (
        (c) => TipsRepository(c).fetchMotivationalMessages(),
        'created_at.desc.nullslast,id.desc.nullslast',
      ),
      'exchange_foods': (
        (c) => ExchangeFoodRepository(c).fetchAll(),
        'name.asc.nullslast,id.asc.nullslast',
      ),
    };

void main() {
  for (final MapEntry(key: table, value: (fetch, order))
      in _libraries.entries) {
    test('$table: a library past the 1000-row cap loads whole, '
        'in a stable order', () async {
      final fake = fakeSupabase(
        (r) => pagedRows(r, [
          for (var i = 0; i < 1500; i++) {'id': 'id-$i'},
        ]),
      );

      final items = await fetch(fake.client);

      expect(items, hasLength(1500));
      expect(fake.requests, hasLength(2));
      for (final r in fake.requests) {
        expect(r.url.path, '/rest/v1/$table');
        expect(r.url.queryParameters['order'], order);
      }
    });
  }
}
