import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nutri_flow/data/repositories/recipe_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fake_supabase.dart';

void main() {
  group('delete', () {
    /// No plan uses the recipe; every other request succeeds.
    http.Response unused(http.Request r) => json(<Object>[]);

    List<http.Request> writes(List<http.Request> requests) => [
      for (final r in requests)
        if (r.method != 'GET') r,
    ];

    test('deletes the row first, then its photo', () async {
      final fake = fakeSupabase(unused);

      await RecipeRepository(fake.client).delete('r1');

      final done = writes(fake.requests);
      expect(done, hasLength(2));
      final row = done.first;
      expect(row.method, 'DELETE');
      expect(row.url.path, '/rest/v1/recipes');
      expect(row.url.queryParameters['id'], 'eq.r1');
      final photo = done.last;
      expect(photo.url.path, '/storage/v1/object/recipe-images');
      expect(jsonDecode(photo.body), {
        'prefixes': ['r1.jpg'],
      });
    });

    test('a recipe plans use keeps its photo: the plans now show it '
        '(the database copies the recipe into them on delete)', () async {
      final fake = fakeSupabase(
        (r) => r.url.path == '/rest/v1/plan_meals'
            ? json([
                {'id': 'm1'},
              ])
            : json(<Object>[]),
      );

      await RecipeRepository(fake.client).delete('r1');

      final uses = fake.requests.first;
      expect(uses.url.path, '/rest/v1/plan_meals');
      expect(uses.url.queryParameters['recipe_id'], 'eq.r1');
      expect(writes(fake.requests).single.url.path, '/rest/v1/recipes');
    });

    test('a recipe that could not be deleted keeps its photo', () async {
      final fake = fakeSupabase(
        (r) => r.method == 'DELETE'
            ? json({'code': '42501', 'message': 'denied'}, status: 403)
            : json(<Object>[]),
      );

      await expectLater(
        RecipeRepository(fake.client).delete('r1'),
        throwsA(isA<PostgrestException>()),
      );
      expect(writes(fake.requests).single.url.path, '/rest/v1/recipes');
    });

    test('a photo that cannot be removed does not fail the delete', () async {
      final fake = fakeSupabase(
        (r) => r.url.path.startsWith('/storage')
            ? json({
                'statusCode': '500',
                'error': 'x',
                'message': 'x',
              }, status: 500)
            : json(<Object>[]),
      );

      await RecipeRepository(fake.client).delete('r1');

      expect(writes(fake.requests), hasLength(2));
    });
  });

  test('uploading while signed out fails as an Exception callers catch, '
      'not an Error', () async {
    final fake = fakeSupabase((_) => json(<Object>[]));

    await expectLater(
      RecipeRepository(
        fake.client,
      ).uploadImage(recipeId: 'r1', bytes: Uint8List(4)),
      throwsA(isA<AuthException>()),
    );
    expect(
      fake.requests.where((r) => r.url.path.startsWith('/storage')),
      isEmpty,
    );
  });
}
