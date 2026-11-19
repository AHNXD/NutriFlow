import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nutri_flow/data/repositories/image_upload.dart';
import 'package:nutri_flow/data/repositories/recipe_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fake_supabase.dart';
import 'image_bytes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

  group('uploadImage', () {
    List<http.Request> uploads(List<http.Request> requests) => [
      for (final r in requests)
        if (r.url.path.startsWith('/storage')) r,
    ];

    Future<({RecipeRepository repo, List<http.Request> requests})> signedIn({
      ImageCompressor? compress,
      http.Response Function(http.Request)? answer,
    }) async {
      final fake = fakeSupabase(answer ?? (_) => json({'Key': 'k'}));
      await signInAs(fake.client, 'u1');
      return (
        repo: RecipeRepository(fake.client, compress: compress),
        requests: fake.requests,
      );
    }

    Matcher failure(ImageUploadFailureCode code) =>
        throwsA(isA<ImageUploadFailure>().having((f) => f.code, 'code', code));

    test('the compressed photo goes to the account folder as a JPEG', () async {
      final s = await signedIn(compress: (_) async => jpeg());

      final url = await s.repo.uploadImage(recipeId: 'r1', bytes: png());

      final up = uploads(s.requests).single;
      expect(up.url.path, '/storage/v1/object/recipe-images/u1/r1.jpg');
      expect(uploadedContentType(up.bodyBytes), 'image/jpeg');
      expect(url, contains('/recipe-images/u1/r1.jpg?v='));
    });

    test('a photo still over 2 MB after compression is refused, '
        'and nothing is uploaded', () async {
      final s = await signedIn(
        compress: (_) async => jpeg(size: maxImageUploadBytes + 1),
      );

      await expectLater(
        s.repo.uploadImage(recipeId: 'r1', bytes: jpeg()),
        failure(ImageUploadFailureCode.tooLarge),
      );
      expect(uploads(s.requests), isEmpty);
    });

    test('when compression fails the original '
        'must pass the same checks', () async {
      final s = await signedIn(compress: (_) async => throw Exception('codec'));

      await expectLater(
        s.repo.uploadImage(
          recipeId: 'r1',
          bytes: jpeg(size: maxImageUploadBytes + 1),
        ),
        failure(ImageUploadFailureCode.tooLarge),
      );
      await expectLater(
        s.repo.uploadImage(recipeId: 'r1', bytes: html()),
        failure(ImageUploadFailureCode.notAnImage),
      );
      expect(uploads(s.requests), isEmpty);
    });

    test('the content type sent is the image type the bytes are', () async {
      final s = await signedIn(compress: (_) async => throw Exception('codec'));

      await s.repo.uploadImage(recipeId: 'r1', bytes: png());
      await s.repo.uploadImage(recipeId: 'r2', bytes: webp());

      expect(
        [for (final r in uploads(s.requests)) uploadedContentType(r.bodyBytes)],
        ['image/png', 'image/webp'],
      );
    });

    test("the storage's size refusal is said as such", () async {
      final s = await signedIn(
        compress: (_) async => jpeg(),
        answer: (_) => json({
          'statusCode': '413',
          'error': 'Payload too large',
          'message': 'The object exceeded the maximum allowed size',
        }, status: 413),
      );

      await expectLater(
        s.repo.uploadImage(recipeId: 'r1', bytes: jpeg()),
        failure(ImageUploadFailureCode.tooLarge),
      );
    });
  });
}
