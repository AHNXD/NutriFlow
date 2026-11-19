import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/data/repositories/image_upload.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'image_bytes.dart';

void main() {
  test('the content type comes from the bytes', () {
    expect(imageContentType(jpeg()), 'image/jpeg');
    expect(imageContentType(png()), 'image/png');
    expect(imageContentType(webp()), 'image/webp');
    expect(imageContentType(html()), isNull);
    expect(imageContentType(Uint8List(0)), isNull);
    // RIFF but not WebP (a WAV file).
    expect(
      imageContentType(
        Uint8List.fromList([
          ...'RIFF'.codeUnits,
          0,
          0,
          0,
          0,
          ...'WAVE'.codeUnits,
        ]),
      ),
      isNull,
    );
  });

  test('up to 2 MB of image is accepted, a byte more is not', () {
    expect(
      checkImageUpload(jpeg(size: maxImageUploadBytes)).contentType,
      'image/jpeg',
    );
    expect(
      () => checkImageUpload(jpeg(size: maxImageUploadBytes + 1)),
      throwsA(
        isA<ImageUploadFailure>().having(
          (f) => f.code,
          'code',
          ImageUploadFailureCode.tooLarge,
        ),
      ),
    );
    expect(
      () => checkImageUpload(html()),
      throwsA(
        isA<ImageUploadFailure>().having(
          (f) => f.code,
          'code',
          ImageUploadFailureCode.notAnImage,
        ),
      ),
    );
  });

  test(
    "the storage's own size and type refusals are worded the same",
    () async {
      Future<ImageUploadFailureCode?> codeFor(StorageException e) async {
        try {
          await refusalsAsImageFailure<void>(() async => throw e);
        } on ImageUploadFailure catch (f) {
          return f.code;
        }
        return null;
      }

      expect(
        await codeFor(const StorageException('x', statusCode: '413')),
        ImageUploadFailureCode.tooLarge,
      );
      expect(
        await codeFor(
          const StorageException(
            'x',
            statusCode: '400',
            error: 'EntityTooLarge',
          ),
        ),
        ImageUploadFailureCode.tooLarge,
      );
      expect(
        await codeFor(
          const StorageException(
            'x',
            statusCode: '415',
            error: 'invalid_mime_type',
          ),
        ),
        ImageUploadFailureCode.notAnImage,
      );
      // Anything else stays the storage's failure.
      await expectLater(
        refusalsAsImageFailure<void>(
          () async => throw const StorageException('x', statusCode: '403'),
        ),
        throwsA(isA<StorageException>()),
      );
    },
  );
}
