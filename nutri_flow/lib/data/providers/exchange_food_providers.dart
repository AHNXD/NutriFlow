import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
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
    final food = state.valueOrNull?.where((x) => x.id == id).firstOrNull;
    await _repository.delete(id);
    _apply((current) => current.where((x) => x.id != id).toList());
    // A saved copy gone: its public food is saveable again. (Unknown
    // when the bank is not loaded: reload to be sure.)
    if (food == null || food.sourceFoodId != null) {
      ref.invalidate(publicFoodsProvider);
    }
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
/// plan builder's picker): its text, what it matches, and the exchange
/// group the public foods are limited to (searched on the server, so it
/// covers every page, not only those loaded).
@immutable
class FoodQuery {
  const FoodQuery({this.text = '', this.by = FoodSearchBy.food, this.group});
  final String text;
  final FoodSearchBy by;
  final ExchangeGroup? group;

  FoodQuery copyWith({
    String? text,
    FoodSearchBy? by,
    ExchangeGroup? Function()? group,
  }) => FoodQuery(
    text: text ?? this.text,
    by: by ?? this.by,
    group: group == null ? this.group : group(),
  );

  @override
  bool operator ==(Object other) =>
      other is FoodQuery &&
      other.text == text &&
      other.by == by &&
      other.group == group;

  @override
  int get hashCode => Object.hash(text, by, group);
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

  PublicFoods copyWith({
    List<ExchangeFood>? items,
    int? total,
    bool? loadingMore,
  }) => PublicFoods(
    items ?? this.items,
    total ?? this.total,
    loadingMore: loadingMore ?? this.loadingMore,
  );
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
        .search(query: q.text, by: q.by, group: q.group);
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
    final requested = _page + 1;
    state = AsyncData(current.copyWith(loadingMore: true));
    final q = ref.read(foodQueryProvider(arg));
    FoodPage? next;
    try {
      next = await _repository.search(
        query: q.text,
        by: q.by,
        group: q.group,
        page: requested,
      );
    } finally {
      // Any failure, typed or not, must clear the spinner, or this list
      // could never load more again. The error itself goes to the caller.
      // The list as it is now: a save may have changed it meanwhile.
      final latest = state.valueOrNull;
      if (next == null && generation == _generation && latest != null) {
        state = AsyncData(latest.copyWith(loadingMore: false));
      }
    }
    final latest = state.valueOrNull;
    if (generation != _generation || latest == null) return;
    _page = requested;
    // Appended to the list as it is now, so a save made while this page
    // loaded keeps its mark; a row already listed is not listed twice.
    final listed = {for (final f in latest.items) f.id};
    state = AsyncData(
      PublicFoods([
        ...latest.items,
        for (final f in next.items)
          if (!listed.contains(f.id)) f,
      ], next.total),
    );
  }

  /// Saves [food] to the caller's bank; returns the copy's id. The row
  /// shows its saved state at once; "My bank" reloads.
  ///
  /// A food withdrawn since the list loaded (made private, deleted or
  /// hidden) leaves the list, and [FoodNoLongerSharedException] goes on to
  /// the caller to say so.
  Future<String> save(ExchangeFood food) async {
    final String copyId;
    try {
      copyId = await _repository.saveToMyBank(food.id);
    } on FoodNoLongerSharedException {
      final current = state.valueOrNull;
      if (current != null && current.items.any((f) => f.id == food.id)) {
        state = AsyncData(
          current.copyWith(
            items: [
              for (final f in current.items)
                if (f.id != food.id) f,
            ],
            total: current.total - 1,
          ),
        );
      }
      rethrow;
    }
    _replaceItems(
      (items) => [
        for (final f in items)
          if (f.id == food.id) f.copyWith(savedCopyId: () => copyId) else f,
      ],
    );
    ref.invalidate(exchangeFoodListProvider);
    return copyId;
  }

  /// Changes the listed rows only: the total, and a page still loading
  /// ([PublicFoods.loadingMore]), are kept.
  void _replaceItems(List<ExchangeFood> Function(List<ExchangeFood>) change) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(items: change(current.items)));
  }
}
