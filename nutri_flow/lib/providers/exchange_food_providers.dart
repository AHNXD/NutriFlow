import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/exchange_food.dart';
import '../services/exchange_food_service.dart';
import '../services/supabase_client_provider.dart';

final exchangeFoodServiceProvider = Provider<ExchangeFoodService>((ref) {
  return ExchangeFoodService(ref.watch(supabaseClientProvider));
});

final exchangeFoodListProvider =
    AsyncNotifierProvider<ExchangeFoodNotifier, List<ExchangeFood>>(
      ExchangeFoodNotifier.new,
    );

class ExchangeFoodNotifier extends AsyncNotifier<List<ExchangeFood>> {
  ExchangeFoodService get _service => ref.read(exchangeFoodServiceProvider);

  @override
  Future<List<ExchangeFood>> build() => _service.fetchAll();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_service.fetchAll);
  }

  Future<void> create(ExchangeFood food) async {
    final created = await _service.create(food);
    state = AsyncData([created, ...state.valueOrNull ?? []]);
  }

  Future<void> updateFood(ExchangeFood food) async {
    final updated = await _service.update(food);
    final current = state.valueOrNull ?? [];
    state = AsyncData([
      for (final x in current)
        if (x.id == updated.id) updated else x,
    ]);
  }

  Future<void> delete(String id) async {
    await _service.delete(id);
    final current = state.valueOrNull ?? [];
    state = AsyncData(current.where((x) => x.id != id).toList());
  }
}

/// The search shared by the food bank's tabs (and, separately, by the
/// plan builder's picker): its text and what it matches.
class FoodQuery {
  const FoodQuery({this.text = '', this.by = FoodSearchBy.food});
  final String text;
  final FoodSearchBy by;

  @override
  bool operator ==(Object other) =>
      other is FoodQuery && other.text == text && other.by == by;

  @override
  int get hashCode => Object.hash(text, by);
}

/// One search per place it is shown ('bank', 'picker').
final foodQueryProvider = StateProvider.family<FoodQuery, String>(
  (ref, place) => const FoodQuery(),
);

class PublicFoods {
  const PublicFoods(this.items, this.total, {this.loadingMore = false});
  final List<ExchangeFood> items;
  final int total;
  final bool loadingMore;
  bool get hasMore => items.length < total;
}

/// Other dietitians' public foods for a place's query, paged.
final publicFoodsProvider = AsyncNotifierProvider.autoDispose
    .family<PublicFoodsNotifier, PublicFoods, String>(PublicFoodsNotifier.new);

class PublicFoodsNotifier
    extends AutoDisposeFamilyAsyncNotifier<PublicFoods, String> {
  static const pageSize = 40;
  int _page = 0;

  ExchangeFoodService get _service => ref.read(exchangeFoodServiceProvider);

  @override
  Future<PublicFoods> build(String place) async {
    final q = ref.watch(foodQueryProvider(place));
    _page = 0;
    final page = await ref
        .watch(exchangeFoodServiceProvider)
        .search(query: q.text, by: q.by, pageSize: pageSize);
    return PublicFoods(page.items, page.total);
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(
      PublicFoods(current.items, current.total, loadingMore: true),
    );
    final q = ref.read(foodQueryProvider(arg));
    try {
      final next = await _service.search(
        query: q.text,
        by: q.by,
        page: _page + 1,
        pageSize: pageSize,
      );
      _page++;
      state = AsyncData(
        PublicFoods([...current.items, ...next.items], next.total),
      );
    } catch (_) {
      state = AsyncData(PublicFoods(current.items, current.total));
      rethrow;
    }
  }

  /// Saves [food] to the caller's bank; returns the copy's id. The row
  /// shows its saved state at once; "My bank" reloads.
  Future<String> save(ExchangeFood food) async {
    final copyId = await _service.saveToMyBank(food.id);
    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncData(
        PublicFoods([
          for (final f in current.items)
            f.id == food.id ? f.copyWith(savedCopyId: () => copyId) : f,
        ], current.total),
      );
    }
    ref.invalidate(exchangeFoodListProvider);
    return copyId;
  }
}
