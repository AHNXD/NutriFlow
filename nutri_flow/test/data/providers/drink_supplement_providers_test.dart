import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/helper_drink.dart';
import 'package:nutri_flow/core/models/supplement.dart';
import 'package:nutri_flow/data/providers/drink_supplement_providers.dart';

import '../../support/fake_data.dart';
import 'offline_once.dart';

class _DrinksOfflineAtLaunch extends FakeDrinkRepository with OfflineOnce {
  _DrinksOfflineAtLaunch() : super(const FakeBehaviour());

  @override
  Future<List<HelperDrink>> fetchAll() async {
    failFirstRead();
    return await super.fetchAll();
  }
}

class _SupplementsOfflineAtLaunch extends FakeSupplementRepository
    with OfflineOnce {
  _SupplementsOfflineAtLaunch() : super(const FakeBehaviour());

  @override
  Future<List<Supplement>> fetchAll() async {
    failFirstRead();
    return await super.fetchAll();
  }
}

void main() {
  test(
    'a drink added after a failed first load shows the whole bank',
    () async {
      final c = ProviderContainer(
        overrides: [
          helperDrinkRepositoryProvider.overrideWithValue(
            _DrinksOfflineAtLaunch(),
          ),
        ],
      );
      addTearDown(c.dispose);
      final sub = c.listen(helperDrinkListProvider, (_, _) {});
      addTearDown(sub.close);
      await expectLater(
        c.read(helperDrinkListProvider.future),
        throwsA(isA<Offline>()),
      );

      await c
          .read(helperDrinkListProvider.notifier)
          .create(const HelperDrink(id: '', name: 'ماء بالليمون'));

      final drinks = await c.read(helperDrinkListProvider.future);
      expect(drinks, hasLength(sampleDrinks.length + 1));
    },
  );

  test(
    'a supplement edited after a failed first load leaves the rest',
    () async {
      final c = ProviderContainer(
        overrides: [
          supplementRepositoryProvider.overrideWithValue(
            _SupplementsOfflineAtLaunch(),
          ),
        ],
      );
      addTearDown(c.dispose);
      final sub = c.listen(supplementListProvider, (_, _) {});
      addTearDown(sub.close);
      await expectLater(
        c.read(supplementListProvider.future),
        throwsA(isA<Offline>()),
      );

      final first = sampleSupplements.first;
      await c
          .read(supplementListProvider.notifier)
          .updateSupplement(Supplement(id: first.id, name: 'معدّل'));

      final list = await c.read(supplementListProvider.future);
      expect(list, hasLength(sampleSupplements.length));
      expect(list.firstWhere((s) => s.id == first.id).name, 'معدّل');
    },
  );
}
