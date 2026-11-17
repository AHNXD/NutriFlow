import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/food_list_item.dart';
import 'package:nutri_flow/data/providers/food_list_providers.dart';

import '../../support/fake_data.dart';
import 'offline_once.dart';

class _OfflineAtLaunch extends FakeFoodListRepository with OfflineOnce {
  _OfflineAtLaunch() : super(const FakeBehaviour());

  @override
  Future<List<FoodListItem>> fetchAll() async {
    failFirstRead();
    return await super.fetchAll();
  }
}

void main() {
  test(
    'an item added after a failed first load shows the whole list',
    () async {
      final c = ProviderContainer(
        overrides: [
          foodListRepositoryProvider.overrideWithValue(_OfflineAtLaunch()),
        ],
      );
      addTearDown(c.dispose);
      final sub = c.listen(foodListProvider, (_, _) {});
      addTearDown(sub.close);
      await expectLater(
        c.read(foodListProvider.future),
        throwsA(isA<Offline>()),
      );

      await c
          .read(foodListProvider.notifier)
          .create(
            const FoodListItem(
              id: '',
              listType: FoodListType.forbidden,
              category: 'مشروبات',
              item: 'مشروبات غازية',
            ),
          );

      final items = await c.read(foodListProvider.future);
      expect(items, hasLength(sampleFoodList.length + 1));
    },
  );
}
