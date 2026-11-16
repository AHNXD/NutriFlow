import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/data/providers/exchange_food_providers.dart';
import 'package:nutri_flow/data/repositories/exchange_food_repository.dart';

import '../support/fake_data.dart';

void main() {
  test('a search row carries visibility, owner and saved state', () {
    final f = ExchangeFood.fromMap({
      'id': 'f',
      'name': 'فول',
      'exchanges': [
        {'group': 'starch', 'count': 1},
      ],
      'visibility': 'public',
      'owner_name': 'د. عمر',
      'is_mine': false,
      'saved_copy_id': 'c1',
      'hidden': false,
    });
    expect(f.visibility, FoodVisibility.public);
    expect(f.ownerName, 'د. عمر');
    expect(f.isMine, isFalse);
    expect(f.isSaved, isTrue);
    expect(
      const ExchangeFood(id: 'x', name: 'y').toInsertMap()['visibility'],
      'private',
      reason: 'new foods are private unless the owner shares them',
    );
  });

  test('saving a public food marks it saved and fills my bank', () async {
    final c = ProviderContainer(overrides: fakeOverrides());
    addTearDown(c.dispose);
    final service =
        c.read(exchangeFoodRepositoryProvider) as FakeExchangeFoodRepository;
    final sub = c.listen(publicFoodsProvider('bank'), (_, _) {});
    addTearDown(sub.close);
    final page = await c.read(publicFoodsProvider('bank').future);
    final food = page.items.first;
    expect(food.isSaved, isFalse);

    final copy = await c.read(publicFoodsProvider('bank').notifier).save(food);
    expect(
      c.read(publicFoodsProvider('bank')).requireValue.items.first.savedCopyId,
      copy,
    );
    final mine = await c.read(exchangeFoodListProvider.future);
    expect(mine.where((f) => f.sourceFoodId == food.id), hasLength(1));

    // Saving again returns the same copy.
    expect(await c.read(publicFoodsProvider('bank').notifier).save(food), copy);
    expect(service.saved, [food.id]);
  });

  test('each place keeps its own query', () async {
    final c = ProviderContainer(overrides: fakeOverrides());
    addTearDown(c.dispose);
    c.read(foodQueryProvider('picker').notifier).state = const FoodQuery(
      text: 'عمر',
      by: FoodSearchBy.owner,
    );
    expect(c.read(foodQueryProvider('bank')).text, '');
    final sub = c.listen(publicFoodsProvider('picker'), (_, _) {});
    addTearDown(sub.close);
    final page = await c.read(publicFoodsProvider('picker').future);
    expect(page.items.map((f) => f.name), ['منقوشة زعتر']);
  });
}
