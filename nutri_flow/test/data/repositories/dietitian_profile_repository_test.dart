import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nutri_flow/data/repositories/dietitian_profile_repository.dart';
import 'package:nutri_flow/data/repositories/image_upload.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fake_supabase.dart';
import 'image_bytes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('uploading a logo while signed out fails as an Exception callers '
      'catch, not an Error', () async {
    final fake = fakeSupabase((_) => json(<Object>[]));

    await expectLater(
      DietitianProfileRepository(fake.client).uploadLogo(Uint8List(4)),
      throwsA(isA<AuthException>()),
    );
    expect(fake.requests, isEmpty);
  });

  group('uploadLogo', () {
    List<http.Request> uploads(List<http.Request> requests) => [
      for (final r in requests)
        if (r.method == 'POST' && r.url.path.startsWith('/storage')) r,
    ];

    Future<({DietitianProfileRepository repo, List<http.Request> requests})>
    signedIn({ImageCompressor? compress}) async {
      // An upload answers with its key, a removal with what it removed.
      final fake = fakeSupabase(
        (r) => r.method == 'DELETE' ? json(<Object>[]) : json({'Key': 'k'}),
      );
      await signInAs(fake.client, 'u1');
      return (
        repo: DietitianProfileRepository(fake.client, compress: compress),
        requests: fake.requests,
      );
    }

    Matcher failure(ImageUploadFailureCode code) =>
        throwsA(isA<ImageUploadFailure>().having((f) => f.code, 'code', code));

    test('the compressed logo goes to the account folder as a PNG', () async {
      final s = await signedIn(compress: (_) async => png());

      final url = await s.repo.uploadLogo(jpeg());

      final up = uploads(s.requests).single;
      expect(up.url.path, '/storage/v1/object/dietitian-logo/u1/logo.png');
      expect(uploadedContentType(up.bodyBytes), 'image/png');
      expect(url, contains('/dietitian-logo/u1/logo.png?v='));
    });

    test('a logo over 2 MB after compression is refused, '
        'and nothing is uploaded', () async {
      final s = await signedIn(
        compress: (_) async => png(size: maxImageUploadBytes + 1),
      );

      await expectLater(
        s.repo.uploadLogo(png()),
        failure(ImageUploadFailureCode.tooLarge),
      );
      expect(uploads(s.requests), isEmpty);
    });

    test('an original that is not an image or over 2 MB is refused when it '
        'cannot be compressed', () async {
      final s = await signedIn(compress: (_) async => throw Exception('codec'));

      await expectLater(
        s.repo.uploadLogo(html()),
        failure(ImageUploadFailureCode.notAnImage),
      );
      await expectLater(
        s.repo.uploadLogo(png(size: maxImageUploadBytes + 1)),
        failure(ImageUploadFailureCode.tooLarge),
      );
      expect(uploads(s.requests), isEmpty);
    });

    test('an original JPEG logo is sent as a JPEG, not labelled PNG', () async {
      final s = await signedIn(compress: (_) async => throw Exception('codec'));

      await s.repo.uploadLogo(jpeg());

      expect(
        uploadedContentType(uploads(s.requests).single.bodyBytes),
        'image/jpeg',
      );
    });
  });
}
