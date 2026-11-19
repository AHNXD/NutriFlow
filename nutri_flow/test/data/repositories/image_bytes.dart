import 'dart:convert';
import 'dart:typed_data';

/// Bytes that start like a JPEG, [size] long.
Uint8List jpeg({int size = 64}) =>
    Uint8List(size)..setAll(0, const [0xFF, 0xD8, 0xFF, 0xE0]);

/// Bytes that start like a PNG, [size] long.
Uint8List png({int size = 64}) =>
    Uint8List(size)
      ..setAll(0, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);

/// Bytes that start like a WebP image, [size] long.
Uint8List webp({int size = 64}) => Uint8List(size)
  ..setAll(0, 'RIFF'.codeUnits)
  ..setAll(8, 'WEBP'.codeUnits);

/// A web page: what must never be served from the storage as an image.
Uint8List html() =>
    Uint8List.fromList(utf8.encode('<html><script>alert(1)</script></html>'));

/// The content type of the uploaded file part of a storage [body]
/// (multipart), or null when there is none.
String? uploadedContentType(Uint8List body) {
  final text = latin1.decode(body);
  final match = RegExp(
    r'content-type:\s*([^\r\n]+)',
    caseSensitive: false,
  ).allMatches(text).lastOrNull;
  return match?.group(1)?.trim();
}
