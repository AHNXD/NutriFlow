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

/// A list loaded a page at a time: what is loaded so far, out of [total].
class PagedList<T> {
  const PagedList(this.items, this.total, {this.loadingMore = false});
  final List<T> items;
  final int total;
  final bool loadingMore;

  bool get hasMore => items.length < total;
}

/// The paging both admin lists share: the first page on build, the next
/// on [loadMore].
mixin _Paged<T> on AutoDisposeAsyncNotifier<PagedList<T>> {
  int _page = 0;

  /// Bumped by every first page: a later page fetched for an earlier
  /// generation belongs to another list.
  int _generation = 0;

  /// Page [page] of the list as it is queried now.
  Future<({List<T> items, int total})> fetchPage(int page);

  /// What makes two rows the same row.
  String idOf(T item);

  Future<PagedList<T>> firstPage() async {
    _page = 0;
    _generation++;
    final first = await fetchPage(0);
    return PagedList(first.items, first.total);
  }

  void _setLoadingMore({required bool loading}) {
    final now = state.valueOrNull;
    if (now == null) return;
    state = AsyncData(PagedList(now.items, now.total, loadingMore: loading));
  }

  /// The next page, appended to the rows as they are when it arrives.
  /// Throws when it could not be loaded (the list stays as it was). A page
  /// that arrives after the query changed or the list was reloaded is
  /// dropped. A row already shown (the list shifted between pages) is not
  /// repeated.
  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || !current.hasMore || current.loadingMore) return;
    final generation = _generation;
    _setLoadingMore(loading: true);
    final ({List<T> items, int total}) next;
    try {
      next = await fetchPage(_page + 1);
    } on Exception {
      if (generation == _generation) _setLoadingMore(loading: false);
      rethrow;
    }
    if (generation != _generation) return;
    _page++;
    final now = state.valueOrNull ?? current;
    final shown = {for (final x in now.items) idOf(x)};
    final items = [
      ...now.items,
      for (final x in next.items)
        if (!shown.contains(idOf(x))) x,
    ];
    // A page past the end has no total; what is loaded is then all.
    final total = next.items.isEmpty ? items.length : next.total;
    state = AsyncData(PagedList(items, total));
  }
}

/// Paged: the first page for the current query, more on demand.
final AutoDisposeAsyncNotifierProvider<
  DietitiansNotifier,
  PagedList<DietitianSummary>
>
dietitiansProvider =
    AsyncNotifierProvider.autoDispose<
      DietitiansNotifier,
      PagedList<DietitianSummary>
    >(DietitiansNotifier.new);

class DietitiansNotifier
    extends AutoDisposeAsyncNotifier<PagedList<DietitianSummary>>
    with _Paged<DietitianSummary> {
  @override
  Future<PagedList<DietitianSummary>> build() {
    ref.watch(dietitianQueryProvider);
    return firstPage();
  }

  @override
  Future<({List<DietitianSummary> items, int total})> fetchPage(
    int page,
  ) async {
    final q = ref.read(dietitianQueryProvider);
    final result = await ref
        .read(adminServiceProvider)
        .dietitians(search: q.search, standing: q.standing, page: page);
    return (items: result.items, total: result.total);
  }

  @override
  String idOf(DietitianSummary item) => item.id;

  /// After an action changed a row (status, days left).
  Future<void> refresh() async {
    ref
      ..invalidate(adminOverviewProvider)
      ..invalidate(dietitianProvider)
      ..invalidateSelf();
    await future;
  }
}

/// Which dietitian [dietitianProvider] fetches.
typedef DietitianKey = ({String id, String email});

/// One dietitian as the server has them now; null when not found. The
/// detail shows this rather than the list's row: after an action the row
/// can leave the list (another filter, a page not reloaded) while the
/// detail stays open, and it must still show where they stand.
final AutoDisposeFutureProviderFamily<DietitianSummary?, DietitianKey>
dietitianProvider = FutureProvider.autoDispose
    .family<DietitianSummary?, DietitianKey>((ref, key) async {
      // There is no lookup by id; the email is unique and the search
      // matches it as text. The id picks the row among near matches.
      if (key.email.isEmpty) return null;
      final page = await ref
          .watch(adminServiceProvider)
          .dietitians(search: key.email, pageSize: 200);
      return page.items.where((d) => d.id == key.id).firstOrNull;
    });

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

/// Paged like the dietitians: the first page for the search, more on
/// demand.
final AutoDisposeAsyncNotifierProvider<
  SharedFoodsNotifier,
  PagedList<SharedFood>
>
sharedFoodsProvider =
    AsyncNotifierProvider.autoDispose<
      SharedFoodsNotifier,
      PagedList<SharedFood>
    >(SharedFoodsNotifier.new);

class SharedFoodsNotifier
    extends AutoDisposeAsyncNotifier<PagedList<SharedFood>>
    with _Paged<SharedFood> {
  AdminService get _s => ref.read(adminServiceProvider);

  @override
  Future<PagedList<SharedFood>> build() {
    ref
      ..watch(adminServiceProvider)
      ..watch(sharedFoodQueryProvider);
    return firstPage();
  }

  @override
  Future<({List<SharedFood> items, int total})> fetchPage(int page) async {
    final result = await _s.sharedFoods(
      query: ref.read(sharedFoodQueryProvider),
      page: page,
    );
    return (items: result.items, total: result.total);
  }

  @override
  String idOf(SharedFood item) => item.id;

  /// The list with [id]'s row changed by [change].
  void _updateRow(String id, SharedFood Function(SharedFood) change) {
    final now = state.valueOrNull;
    if (now == null) return;
    state = AsyncData(
      PagedList(
        [
          for (final x in now.items)
            if (x.id == id) change(x) else x,
        ],
        now.total,
        loadingMore: now.loadingMore,
      ),
    );
  }

  static SharedFood _withHidden(SharedFood x, {required bool hidden}) =>
      SharedFood(
        id: x.id,
        name: x.name,
        ownerName: x.ownerName,
        householdMeasure: x.householdMeasure,
        hidden: hidden,
      );

  /// Optimistic: the row changes at once and changes back if the server
  /// refused. Throws then. Only this row changes back: what happened to
  /// other rows meanwhile stays.
  Future<void> setHidden(SharedFood f, {required bool hidden}) async {
    _updateRow(f.id, (x) => _withHidden(x, hidden: hidden));
    try {
      await _s.setFoodHidden(f.id, hidden: hidden);
    } on Exception {
      _updateRow(f.id, (x) => _withHidden(x, hidden: !hidden));
      rethrow;
    }
  }

  Future<void> delete(SharedFood f) async {
    await _s.deleteFood(f.id);
    final now = state.valueOrNull;
    if (now == null) return;
    final items = [
      for (final x in now.items)
        if (x.id != f.id) x,
    ];
    state = AsyncData(
      PagedList(
        items,
        now.total - (now.items.length - items.length),
        loadingMore: now.loadingMore,
      ),
    );
  }
}
