import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/data/repositories/recipe_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fake_supabase.dart';

void main() {
  group('delete', () {
    test('deletes the row first, then its photo', () async {
      final fake = fakeSupabase((_) => json(<Object>[]));

      await RecipeRepository(fake.client).delete('r1');

      expect(fake.requests, hasLength(2));
      final row = fake.requests.first;
      expect(row.method, 'DELETE');
      expect(row.url.path, '/rest/v1/recipes');
      expect(row.url.queryParameters['id'], 'eq.r1');
      final photo = fake.requests.last;
      expect(photo.url.path, '/storage/v1/object/recipe-images');
      expect(jsonDecode(photo.body), {
        'prefixes': ['r1.jpg'],
      });
    });

    test('a recipe that could not be deleted keeps its photo', () async {
      final fake = fakeSupabase(
        (_) => json({'code': '42501', 'message': 'denied'}, status: 403),
      );

      await expectLater(
        RecipeRepository(fake.client).delete('r1'),
        throwsA(isA<PostgrestException>()),
      );
      expect(fake.requests, hasLength(1));
      expect(fake.requests.single.url.path, '/rest/v1/recipes');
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

      expect(fake.requests, hasLength(2));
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
