import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb; // adaptive-ok
import 'package:supabase_flutter/supabase_flutter.dart';

/// The largest image either storage bucket takes, after compression. The
/// same limit is the buckets' `file_size_limit` (migration
/// 20261119100000_storage_bucket_limits): the app refuses first so the
/// user hears why, in words.
const int maxImageUploadBytes = 2 * 1024 * 1024;

/// What the buckets accept (their `allowed_mime_types`). The content type
/// of an upload always comes from its bytes, never from a file name.
const _imageTypes = ['image/jpeg', 'image/png', 'image/webp'];

/// flutter_image_compress only ships native codecs for Android/iOS/macOS/Web.
/// On Windows/Linux desktop the original bytes go up instead (still within
/// [maxImageUploadBytes] and still an image, or refused).
bool get imageCompressionSupported =>
    kIsWeb || // adaptive-ok: plugin support, not layout
    Platform.isAndroid || // adaptive-ok
    Platform.isIOS || // adaptive-ok
    Platform.isMacOS; // adaptive-ok

/// Re-encodes picked image bytes before upload.
typedef ImageCompressor = Future<Uint8List> Function(Uint8List bytes);

enum ImageUploadFailureCode {
  /// Over [maxImageUploadBytes] even after compression.
  tooLarge,

  /// Not a JPEG, PNG or WebP image.
  notAnImage,
}

/// An image the app will not upload, or the storage refused, with why.
class ImageUploadFailure implements Exception {
  const ImageUploadFailure(this.code);

  final ImageUploadFailureCode code;

  @override
  String toString() => 'ImageUploadFailure(${code.name})';
}

/// The content type of [bytes], read from their first bytes, or null when
/// they are not a JPEG, PNG or WebP image.
String? imageContentType(Uint8List bytes) {
  bool startsWith(List<int> sig, [int at = 0]) {
    if (bytes.length < at + sig.length) return false;
    for (var i = 0; i < sig.length; i++) {
      if (bytes[at + i] != sig[i]) return false;
    }
    return true;
  }

  if (startsWith(const [0xFF, 0xD8, 0xFF])) return _imageTypes[0];
  if (startsWith(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
    return _imageTypes[1];
  }
  // RIFF....WEBP
  if (startsWith(const [0x52, 0x49, 0x46, 0x46]) &&
      startsWith(const [0x57, 0x45, 0x42, 0x50], 8)) {
    return _imageTypes[2];
  }
  return null;
}

/// [bytes] with their content type, ready to upload, or an
/// [ImageUploadFailure] when they are too large or not an image.
({Uint8List bytes, String contentType}) checkImageUpload(Uint8List bytes) {
  final type = imageContentType(bytes);
  if (type == null) {
    throw const ImageUploadFailure(ImageUploadFailureCode.notAnImage);
  }
  if (bytes.length > maxImageUploadBytes) {
    throw const ImageUploadFailure(ImageUploadFailureCode.tooLarge);
  }
  return (bytes: bytes, contentType: type);
}

/// Runs [upload], turning the storage's own refusals of size or type (when
/// its limits are tighter than the app's) into an [ImageUploadFailure].
Future<T> refusalsAsImageFailure<T>(Future<T> Function() upload) async {
  try {
    return await upload();
  } on StorageException catch (e) {
    final code = switch ((e.statusCode, e.error)) {
      ('413', _) || (_, 'EntityTooLarge') => ImageUploadFailureCode.tooLarge,
      ('415', _) ||
      (_, 'invalid_mime_type') => ImageUploadFailureCode.notAnImage,
      _ => null,
    };
    if (code == null) rethrow;
    throw ImageUploadFailure(code);
  }
}
