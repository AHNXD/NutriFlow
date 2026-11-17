/// One page of a list paged on the server (`list_plans`, `list_patients`
/// in supabase/migrations/20261116100000_list_pages.sql).
class ListPage<T> {
  const ListPage(this.items, this.total);

  /// Rows of a paged RPC: every row carries `total`, the count of all
  /// matches. A row [item] cannot read (null) is left out rather than
  /// failing the page.
  factory ListPage.fromRows(
    Object? rows,
    T? Function(Map<String, dynamic> row) item,
  ) {
    final list = [
      if (rows is List)
        for (final r in rows)
          if (r is Map<String, dynamic>) r,
    ];
    final total = list.isEmpty ? null : list.first['total'];
    return ListPage([
      for (final r in list)
        if (item(r) case final T value) value,
    ], total is num ? total.toInt() : 0);
  }

  final List<T> items;

  /// Every match, across all pages. 0 on a page past the end: keep the
  /// total of the first page.
  final int total;

  /// Whether a list showing [loaded] items has more to fetch.
  bool hasMoreAfter(int loaded) => loaded < total;
}
