import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/data/repositories/whole_list.dart';

import 'fake_supabase.dart';

void main() {
  test('reads past the row cap a page at a time, in order', () async {
    final fake = fakeSupabase(
      (r) => pagedRows(r, [
        for (var i = 0; i < 5; i++) {'id': 'r$i'},
      ]),
    );

    final rows = await fake.client
        .from('tips')
        .select()
        .order('id', ascending: true)
        .allRows(chunk: 2);

    expect([for (final r in rows) r['id']], ['r0', 'r1', 'r2', 'r3', 'r4']);
    expect(
      [for (final r in fake.requests) r.url.queryParameters['offset']],
      ['0', '2', '4'],
    );
    expect(
      fake.requests.every((r) => r.url.queryParameters['limit'] == '2'),
      isTrue,
    );
    expect(
      fake.requests.every(
        (r) => r.url.queryParameters['order'] == 'id.asc.nullslast',
      ),
      isTrue,
    );
  });

  test('a list longer than max-rows is read whole', () async {
    // Supabase answers at most max-rows whatever the limit asked for.
    final fake = fakeSupabase(
      (r) => pagedRows(r, [
        for (var i = 0; i < 2500; i++) {'id': 'r$i'},
      ]),
    );

    final rows = await fake.client.from('tips').select().allRows();

    expect(rows, hasLength(2500));
    expect(rows.last['id'], 'r2499');
    expect(fake.requests, hasLength(3));
  });

  test('a list shorter than one page is one request', () async {
    final fake = fakeSupabase(
      (_) => json([
        {'id': 'a'},
      ]),
    );

    final rows = await fake.client.from('tips').select().allRows();

    expect(rows, hasLength(1));
    expect(fake.requests, hasLength(1));
    expect(fake.requests.single.url.queryParameters['limit'], '1000');
  });

  test('an exact multiple of the page ends on an empty page', () async {
    final fake = fakeSupabase(
      (r) => pagedRows(r, [
        {'id': 'a'},
        {'id': 'b'},
      ]),
    );

    final rows = await fake.client.from('tips').select().allRows(chunk: 2);

    expect(rows, hasLength(2));
    expect(fake.requests, hasLength(2));
  });
}
