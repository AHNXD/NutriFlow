import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_layout.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_thumbnails.dart';
import 'package:nutri_flow/theme/pdf_theme.dart';

/// The export sheet's thumbnails are rendered by the backend
/// (`tools/render_thumbnails.py`, kept fresh by `test_pdf_thumbnails.py`).
/// Here: the app bundles every one the sheet can ask for.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<PdfThumbnails> manifest() async => PdfThumbnails.parse(
    await rootBundle.loadString(PdfThumbnails.manifestPath),
  );

  test('the manifest lists every design in every offered colour, Fresh '
      'Ink once in the brand colour', () async {
    final thumbnails = await manifest();
    final expected = {
      for (final l in PdfLayouts.all)
        if (l.hasFixedColours)
          (l.id, PdfThemes.defaultId)
        else
          for (final t in PdfThemes.offered) (l.id, t.id),
    };
    expect(thumbnails.pairs.toSet(), expected);
    expect(thumbnails.pairs, hasLength(expected.length));
  });

  test('every listed picture is in the bundle and is an image', () async {
    final thumbnails = await manifest();
    for (final asset in thumbnails.assets) {
      final bytes = (await rootBundle.load(asset)).buffer.asUint8List();
      expect(bytes.length, greaterThan(100), reason: asset);
      // Small enough to ship: about 45 KB each at most.
      expect(bytes.length, lessThan(48 * 1024), reason: asset);
      final webp =
          String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
          String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP';
      final png = bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47;
      expect(webp || png, isTrue, reason: asset);
    }
  });

  test('every picture is ${PdfThumbnails.width} x ${PdfThumbnails.height} '
      'px, twice the card size, so no screen scales one up', () async {
    final thumbnails = await manifest();
    for (final asset in thumbnails.assets) {
      final bytes = (await rootBundle.load(asset)).buffer.asUint8List();
      expect(_webpSize(bytes), (
        PdfThumbnails.width,
        PdfThumbnails.height,
      ), reason: asset);
    }
  });

  test('every choice the sheet can make has a picture', () async {
    final thumbnails = await manifest();
    for (final l in PdfLayouts.all) {
      for (final t in PdfThemes.offered) {
        expect(thumbnails.assetFor(l, t.id), isNotNull, reason: '${l.id} $t');
      }
    }
    // Fresh Ink shows its one picture whatever colour is kept.
    expect(
      thumbnails.assetFor(PdfLayouts.freshInk, 'berry'),
      thumbnails.assetFor(PdfLayouts.freshInk, PdfThemes.defaultId),
    );
  });

  test('a manifest of another shape is refused, not half read', () {
    expect(
      () => PdfThumbnails.parse('{"entries": [{"layout": "aurora"}]}'),
      throwsFormatException,
    );
    expect(() => PdfThumbnails.parse('[]'), throwsFormatException);
  });
}

/// The canvas size of a WebP file (RIFF header; lossy VP8, lossless VP8L
/// or extended VP8X), without decoding it.
(int, int) _webpSize(Uint8List b) {
  int le16(int i) => b[i] | b[i + 1] << 8;
  int le24(int i) => b[i] | b[i + 1] << 8 | b[i + 2] << 16;
  final chunk = String.fromCharCodes(b.sublist(12, 16));
  return switch (chunk) {
    // Lossy: the key frame's start code, then 14-bit width and height.
    'VP8 ' => (le16(26) & 0x3fff, le16(28) & 0x3fff),
    // Lossless: a signature byte, then 14-bit width-1 and height-1.
    'VP8L' => (
      (b[21] | (b[22] & 0x3f) << 8) + 1,
      ((b[22] >> 6) | b[23] << 2 | (b[24] & 0x0f) << 10) + 1,
    ),
    // Extended: 24-bit canvas width-1 and height-1.
    'VP8X' => (le24(24) + 1, le24(27) + 1),
    _ => throw FormatException('not a WebP image: $chunk'),
  };
}
