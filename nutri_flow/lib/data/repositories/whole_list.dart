import 'package:supabase_flutter/supabase_flutter.dart';

/// Rows PostgREST returns in one answer at most on Supabase (`max-rows`,
/// 1000 by default). Past it the rest of a table is dropped without an
/// error, so a list read in one request silently loses its last rows.
const wholeListChunk = 1000;

/// Reads a list that is meant to be loaded whole (a clinic's library, a
/// picker's choices) without PostgREST's row cap cutting it short.
extension WholeList on PostgrestTransformBuilder<PostgrestList> {
  /// Every row of this query, [chunk] rows a request, until a short page.
  ///
  /// The query must end its order with a unique column (`id`), so that
  /// consecutive pages neither repeat nor skip a row. [chunk] must not
  /// exceed the project's max-rows. One request for a list shorter than
  /// [chunk], as before.
  Future<PostgrestList> allRows({int chunk = wholeListChunk}) async {
    final rows = <Map<String, dynamic>>[];
    for (var from = 0; ; from += chunk) {
      final page = await range(from, from + chunk - 1);
      rows.addAll(page);
      if (page.length < chunk) return rows;
    }
  }
}
