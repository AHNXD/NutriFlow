import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Rows a list asks the server for at a time (the paged RPCs allow at
/// most 100). A provider so a test can page through a handful of rows.
final listPageSizeProvider = Provider<int>((ref) => 50);

/// A list loaded a page at a time: what is loaded so far, out of [total].
class PagedList<T> {
  const PagedList(this.items, this.total, {this.loadingMore = false});
  final List<T> items;
  final int total;
  final bool loadingMore;

  bool get hasMore => items.length < total;
}

/// The paging every server-paged list shares: the first page on build,
/// the next on [loadMore].
mixin PagedListLoader<T> on AutoDisposeAsyncNotifier<PagedList<T>> {
  int _page = 0;

  /// Bumped by every first page: a later page fetched for an earlier
  /// generation belongs to another list.
  int _generation = 0;

  /// Page [page] of the list as it is queried now.
  Future<({List<T> items, int total})> fetchPage(int page);

  /// What makes two rows the same row.
  String idOf(T item);

  /// The first page; call from build, after watching the query.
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
  /// repeated. Does nothing while a first page loads: the rows on screen
  /// then belong to the query before.
  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null ||
        state.isLoading ||
        !current.hasMore ||
        current.loadingMore) {
      return;
    }
    final generation = _generation;
    _setLoadingMore(loading: true);
    var arrived = false;
    final ({List<T> items, int total}) next;
    try {
      next = await fetchPage(_page + 1);
      arrived = true;
    } finally {
      // Any failure, typed or not, clears the spinner, or the list could
      // never load more again. The error itself goes to the caller.
      if (!arrived && generation == _generation) {
        _setLoadingMore(loading: false);
      }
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
