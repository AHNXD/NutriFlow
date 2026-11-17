import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/data/repositories/exchange_food_repository.dart';
import 'package:nutri_flow/services/supabase_client.dart';

final exchangeFoodRepositoryProvider = Provider<ExchangeFoodRepository>((ref) {
  return ExchangeFoodRepository(ref.watch(supabaseClientProvider));
});

final exchangeFoodListProvider =
    AsyncNotifierProvider<ExchangeFoodNotifier, List<ExchangeFood>>(
      ExchangeFoodNotifier.new,
    );

class ExchangeFoodNotifier extends AsyncNotifier<List<ExchangeFood>> {
  ExchangeFoodRepository get _repository =>
      ref.read(exchangeFoodRepositoryProvider);

  @override
  Future<List<ExchangeFood>> build() => _repository.fetchAll();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_repository.fetchAll);
  }

  Future<void> create(ExchangeFood food) async {
    final created = await _repository.create(food);
    _apply((current) => [created, ...current]);
  }

  Future<void> updateFood(ExchangeFood food) async {
    final updated = await _repository.update(food);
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
  void _apply(List<ExchangeFood> Function(List<ExchangeFood>) change) {
    final current = state.valueOrNull;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    state = AsyncData(change(current));
  }
}

/// The search shared by the food bank's tabs (and, separately, by the
/// plan builder's picker): its text and what it matches.
@immutable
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
final StateProviderFamily<FoodQuery, String> foodQueryProvider =
    StateProvider.family<FoodQuery, String>((ref, place) => const FoodQuery());

class PublicFoods {
  const PublicFoods(this.items, this.total, {this.loadingMore = false});
  final List<ExchangeFood> items;
  final int total;
  final bool loadingMore;
  bool get hasMore => items.length < total;
}

/// Other dietitians' public foods for a place's query, paged.
final AutoDisposeAsyncNotifierProviderFamily<
  PublicFoodsNotifier,
  PublicFoods,
  String
>
publicFoodsProvider = AsyncNotifierProvider.autoDispose
    .family<PublicFoodsNotifier, PublicFoods, String>(PublicFoodsNotifier.new);

class PublicFoodsNotifier
    extends AutoDisposeFamilyAsyncNotifier<PublicFoods, String> {
  static const pageSize = 40;
  int _page = 0;

  /// Bumped by every [build] (a new query). A page requested under an
  /// older query is dropped when it lands, instead of being appended to,
  /// or replacing, the new query's results.
  int _generation = 0;

  ExchangeFoodRepository get _repository =>
      ref.read(exchangeFoodRepositoryProvider);

  @override
  Future<PublicFoods> build(String place) async {
    final q = ref.watch(foodQueryProvider(place));
    _generation++;
    _page = 0;
    final page = await ref
        .watch(exchangeFoodRepositoryProvider)
        .search(query: q.text, by: q.by);
    return PublicFoods(page.items, page.total);
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    // While a new query loads, the items on screen belong to the old one.
    if (current == null ||
        state.isLoading ||
        !current.hasMore ||
        current.loadingMore) {
      return;
    }
    final generation = _generation;
    state = AsyncData(
      PublicFoods(current.items, current.total, loadingMore: true),
    );
    final q = ref.read(foodQueryProvider(arg));
    final FoodPage next;
    try {
      next = await _repository.search(query: q.text, by: q.by, page: _page + 1);
    } on Object {
      // Any failure, typed or not, must clear the spinner, or this list
      // could never load more again. The error itself goes to the caller.
      if (generation == _generation) {
        state = AsyncData(PublicFoods(current.items, current.total));
      }
      rethrow;
    }
    if (generation != _generation) return;
    _page++;
    state = AsyncData(
      PublicFoods([...current.items, ...next.items], next.total),
    );
  }

  /// Saves [food] to the caller's bank; returns the copy's id. The row
  /// shows its saved state at once; "My bank" reloads.
  Future<String> save(ExchangeFood food) async {
    final copyId = await _repository.saveToMyBank(food.id);
    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncData(
        PublicFoods([
          for (final f in current.items)
            if (f.id == food.id) f.copyWith(savedCopyId: () => copyId) else f,
        ], current.total),
      );
    }
    ref.invalidate(exchangeFoodListProvider);
    return copyId;
  }
}
