import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/services/admin_service.dart';

final AutoDisposeFutureProvider<AdminOverview> adminOverviewProvider =
    FutureProvider.autoDispose<AdminOverview>(
      (ref) => ref.watch(adminServiceProvider).overview(),
    );

/// The dietitian list's search text and status filter.
@immutable
class DietitianQuery {
  const DietitianQuery({this.search = '', this.standing});
  final String search;
  final Standing? standing;

  DietitianQuery copyWith({String? search, Standing? Function()? standing}) =>
      DietitianQuery(
        search: search ?? this.search,
        standing: standing == null ? this.standing : standing(),
      );

  @override
  bool operator ==(Object other) =>
      other is DietitianQuery &&
      other.search == search &&
      other.standing == standing;

  @override
  int get hashCode => Object.hash(search, standing);
}

final dietitianQueryProvider = StateProvider<DietitianQuery>(
  (ref) => const DietitianQuery(),
);

class DietitianList {
  const DietitianList(this.items, this.total, {this.loadingMore = false});
  final List<DietitianSummary> items;
  final int total;
  final bool loadingMore;

  bool get hasMore => items.length < total;
}

/// Paged: the first page for the current query, more on demand.
final AutoDisposeAsyncNotifierProvider<DietitiansNotifier, DietitianList>
dietitiansProvider =
    AsyncNotifierProvider.autoDispose<DietitiansNotifier, DietitianList>(
      DietitiansNotifier.new,
    );

class DietitiansNotifier extends AutoDisposeAsyncNotifier<DietitianList> {
  static const pageSize = 50;
  int _page = 0;

  @override
  Future<DietitianList> build() async {
    final q = ref.watch(dietitianQueryProvider);
    _page = 0;
    final page = await ref
        .read(adminServiceProvider)
        .dietitians(search: q.search, standing: q.standing);
    return DietitianList(page.items, page.total);
  }

  /// The next page, appended. Throws when it could not be loaded (the
  /// list stays as it was). A page that arrives after the query changed
  /// or the list was reloaded is dropped: it belongs to another list.
  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || !current.hasMore || current.loadingMore) return;
    final loading = DietitianList(
      current.items,
      current.total,
      loadingMore: true,
    );
    state = AsyncData(loading);
    bool stillCurrent() =>
        state is AsyncData<DietitianList> && identical(state.value, loading);
    final q = ref.read(dietitianQueryProvider);
    final DietitianPage next;
    try {
      next = await ref
          .read(adminServiceProvider)
          .dietitians(search: q.search, standing: q.standing, page: _page + 1);
    } on Exception {
      if (stillCurrent()) {
        state = AsyncData(DietitianList(current.items, current.total));
      }
      rethrow;
    }
    if (!stillCurrent()) return;
    _page++;
    state = AsyncData(
      DietitianList([...current.items, ...next.items], next.total),
    );
  }

  /// After an action changed a row (status, days left).
  Future<void> refresh() async {
    ref
      ..invalidate(adminOverviewProvider)
      ..invalidateSelf();
    await future;
  }
}

final AutoDisposeFutureProviderFamily<List<Subscription>, String>
dietitianHistoryProvider = FutureProvider.autoDispose
    .family<List<Subscription>, String>(
      (ref, id) => ref.watch(adminServiceProvider).history(id),
    );

final AutoDisposeAsyncNotifierProvider<PackagesNotifier, List<Package>>
packagesProvider =
    AsyncNotifierProvider.autoDispose<PackagesNotifier, List<Package>>(
      PackagesNotifier.new,
    );

class PackagesNotifier extends AutoDisposeAsyncNotifier<List<Package>> {
  AdminService get _s => ref.read(adminServiceProvider);

  @override
  Future<List<Package>> build() => ref.watch(adminServiceProvider).packages();

  Future<Package> save(Package p) async {
    final saved = await _s.savePackage(p);
    ref.invalidateSelf();
    return saved;
  }

  /// Throws [AdminFailure] `packageInUse` when it was ever sold.
  Future<void> delete(String id) async {
    await _s.deletePackage(id);
    ref.invalidateSelf();
  }
}

final sharedFoodQueryProvider = StateProvider<String>((ref) => '');

final AutoDisposeAsyncNotifierProvider<SharedFoodsNotifier, List<SharedFood>>
sharedFoodsProvider =
    AsyncNotifierProvider.autoDispose<SharedFoodsNotifier, List<SharedFood>>(
      SharedFoodsNotifier.new,
    );

class SharedFoodsNotifier extends AutoDisposeAsyncNotifier<List<SharedFood>> {
  AdminService get _s => ref.read(adminServiceProvider);

  @override
  Future<List<SharedFood>> build() => ref
      .watch(adminServiceProvider)
      .sharedFoods(query: ref.watch(sharedFoodQueryProvider));

  /// Optimistic: the row changes at once and changes back if the server
  /// refused. Throws then.
  Future<void> setHidden(SharedFood f, {required bool hidden}) async {
    final before = state.valueOrNull ?? const <SharedFood>[];
    state = AsyncData([
      for (final x in before)
        if (x.id == f.id)
          SharedFood(
            id: x.id,
            name: x.name,
            ownerName: x.ownerName,
            householdMeasure: x.householdMeasure,
            hidden: hidden,
          )
        else
          x,
    ]);
    try {
      await _s.setFoodHidden(f.id, hidden: hidden);
    } on Exception {
      state = AsyncData(before);
      rethrow;
    }
  }

  Future<void> delete(SharedFood f) async {
    await _s.deleteFood(f.id);
    state = AsyncData([
      for (final x in state.valueOrNull ?? const <SharedFood>[])
        if (x.id != f.id) x,
    ]);
  }
}
