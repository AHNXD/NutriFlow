import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/data/providers/exchange_food_providers.dart';
import 'package:nutri_flow/data/repositories/exchange_food_repository.dart';

import '../../support/fake_data.dart';
import 'offline_once.dart';

/// Public search with three pages per query, one food per page. A request
/// listed in [held] waits until the test completes it in [pending].
class _PagedSearch extends FakeExchangeFoodRepository {
  _PagedSearch() : super(const FakeBehaviour());

  final requests = <String>[];
  final held = <String>{};
  final pending = <String, Completer<FoodPage>>{};

  static String key(String query, int page) => '$query:$page';

  FoodPage pageFor(String query, int page) => FoodPage([
    ExchangeFood(id: key(query, page), name: query, isMine: false),
  ], 3);

  @override
  Future<FoodPage> search({
    FoodScope scope = FoodScope.public,
    String query = '',
    FoodSearchBy by = FoodSearchBy.food,
    int page = 0,
    int pageSize = 40,
  }) {
    final k = key(query, page);
    requests.add(k);
    if (held.contains(k)) return (pending[k] = Completer<FoodPage>()).future;
    return Future.value(pageFor(query, page));
  }
}

class _OfflineAtLaunch extends FakeExchangeFoodRepository with OfflineOnce {
  _OfflineAtLaunch() : super(const FakeBehaviour());

  @override
  Future<List<ExchangeFood>> fetchAll() async {
    failFirstRead();
    return await super.fetchAll();
  }
}

const _place = 'bank';

ProviderContainer _container(ExchangeFoodRepository repo) {
  final c = ProviderContainer(
    overrides: [exchangeFoodRepositoryProvider.overrideWithValue(repo)],
  );
  addTearDown(c.dispose);
  final sub = c.listen(publicFoodsProvider(_place), (_, _) {});
  addTearDown(sub.close);
  return c;
}

List<String> _ids(ProviderContainer c) => [
  for (final f in c.read(publicFoodsProvider(_place)).requireValue.items) f.id,
];

void main() {
  group('public foods paging', () {
    test('a page of the old query that lands late is dropped', () async {
      final repo = _PagedSearch()..held.add(_PagedSearch.key('', 1));
      final c = _container(repo);
      await c.read(publicFoodsProvider(_place).future);
      final notifier = c.read(publicFoodsProvider(_place).notifier);

      final more = notifier.loadMore();
      c.read(foodQueryProvider(_place).notifier).state = const FoodQuery(
        text: 'فول',
      );
      await c.read(publicFoodsProvider(_place).future);
      expect(_ids(c), ['فول:0']);

      repo.pending[_PagedSearch.key('', 1)]!.complete(repo.pageFor('', 1));
      await more;
      expect(_ids(c), ['فول:0'], reason: 'the new query keeps its results');

      // And the next page of the new query is its page 1, not page 2.
      await c.read(publicFoodsProvider(_place).notifier).loadMore();
      expect(repo.requests.last, 'فول:1');
      expect(_ids(c), ['فول:0', 'فول:1']);
    });

    test('nothing more is loaded while a new query is loading', () async {
      final repo = _PagedSearch()..held.add(_PagedSearch.key('فول', 0));
      final c = _container(repo);
      await c.read(publicFoodsProvider(_place).future);

      c.read(foodQueryProvider(_place).notifier).state = const FoodQuery(
        text: 'فول',
      );
      expect(c.read(publicFoodsProvider(_place)).isLoading, isTrue);
      await c.read(publicFoodsProvider(_place).notifier).loadMore();
      expect(repo.requests, ['', 'فول'].map((q) => _PagedSearch.key(q, 0)));

      repo.pending[_PagedSearch.key('فول', 0)]!.complete(
        repo.pageFor('فول', 0),
      );
      await c.read(publicFoodsProvider(_place).future);
      expect(_ids(c), ['فول:0']);
    });

    test('a failed page clears the spinner and reaches the caller', () async {
      final repo = _PagedSearch()..held.add(_PagedSearch.key('', 1));
      final c = _container(repo);
      await c.read(publicFoodsProvider(_place).future);

      final more = c.read(publicFoodsProvider(_place).notifier).loadMore();
      expect(
        c.read(publicFoodsProvider(_place)).requireValue.loadingMore,
        isTrue,
      );
      repo.pending[_PagedSearch.key('', 1)]!.completeError(const Offline());
      await expectLater(more, throwsA(isA<Offline>()));

      final state = c.read(publicFoodsProvider(_place)).requireValue;
      expect(state.loadingMore, isFalse);
      expect(_ids(c), [':0']);
    });
  });

  test('a food added after a failed first load shows the whole bank', () async {
    final c = ProviderContainer(
      overrides: [
        exchangeFoodRepositoryProvider.overrideWithValue(_OfflineAtLaunch()),
      ],
    );
    addTearDown(c.dispose);
    final sub = c.listen(exchangeFoodListProvider, (_, _) {});
    addTearDown(sub.close);
    await expectLater(
      c.read(exchangeFoodListProvider.future),
      throwsA(isA<Offline>()),
    );

    await c
        .read(exchangeFoodListProvider.notifier)
        .create(const ExchangeFood(id: '', name: 'تمر'));

    final foods = await c.read(exchangeFoodListProvider.future);
    expect(foods, hasLength(sampleExchangeFoods.length + 1));
  });
}
