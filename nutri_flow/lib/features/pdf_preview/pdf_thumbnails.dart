import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_layout.dart';

/// The bundled pictures of each design: its cover and first day page,
/// rendered by the real PDF templates with sample data
/// (`NutriFlow-backend/tools/render_thumbnails.py`), never drawn by hand.
///
/// `manifest.json` lists one picture per (design, offered colour), Fresh
/// Ink once (in the brand colour). The backend's `test_pdf_thumbnails.py`
/// fails when the templates change and the pictures were not rendered
/// again; `test/features/pdf_preview/pdf_thumbnails_test.dart` checks
/// every listed file is in the app bundle.
class PdfThumbnails {
  const PdfThumbnails(this._files);

  /// Parses `manifest.json`: `{"entries": [{"layout", "theme", "file"}]}`.
  /// Throws [FormatException] when it does not have that shape.
  factory PdfThumbnails.parse(String manifest) {
    final json = jsonDecode(manifest);
    if (json case {'entries': final List<Object?> entries}) {
      final files = <(String, String), String>{};
      for (final e in entries) {
        if (e case {
          'layout': final String layout,
          'theme': final String theme,
          'file': final String file,
        }) {
          files[(layout, theme)] = '$dir/${file.split('/').last}';
        } else {
          throw FormatException('pdf thumbnail entry: $e');
        }
      }
      return PdfThumbnails(files);
    }
    throw const FormatException('pdf thumbnail manifest: no entries');
  }

  static const dir = 'assets/pdf_thumbnails';
  static const manifestPath = '$dir/manifest.json';

  /// Every picture's size in pixels: two A4 pages side by side with a
  /// gap, at twice the size the export sheet's cards are laid out at, so
  /// 2x and 3x screens never scale one up (`render_thumbnails.py` WIDTH
  /// and HEIGHT).
  static const width = 720;
  static const height = 492;

  final Map<(String, String), String> _files;

  /// Every (design, colour) pair the manifest lists.
  Iterable<(String, String)> get pairs => _files.keys;

  /// Every picture's asset path.
  Iterable<String> get assets => _files.values;

  /// The picture of [layout] in the colour it prints in when [themeId] is
  /// chosen (Fresh Ink: always the brand's). Null when there is none.
  String? assetFor(PdfLayout layout, String themeId) =>
      _files[(layout.id, layout.themeFor(themeId))];
}

/// The thumbnails' manifest, read once per signed-in session (this
/// provider is kept, so the bundle's own string cache is not needed). A
/// failure leaves the export sheet's cards without pictures; choosing
/// still works.
final pdfThumbnailsProvider = FutureProvider<PdfThumbnails>(
  (ref) async => PdfThumbnails.parse(
    await rootBundle.loadString(PdfThumbnails.manifestPath, cache: false),
  ),
);
