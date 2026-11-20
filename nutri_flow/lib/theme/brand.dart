import 'dart:ui' show Brightness, Color;

import 'package:nutri_flow/theme/brand_art.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';

/// The NutriFlow logo in the app's own colours. The art is generated from
/// brand/ (brand/tools/build_brand.py); the colours are filled in here
/// from the palette slots that hold the same values as the brand files,
/// so the logo can never drift from the palette (test/theme/brand_test.dart).
///
/// - Light: the whole mark, dot included, in `companion` (Forest); the
///   green is too faint on a light page (1.7:1).
/// - Dark: the mark in `ink` (near white), the dot in `accent` (the green).
/// - Tile: `onCompanion` (white) mark and `accent` (green) dot on
///   `companion`.
/// - Reverse: the whole mark in `onBrand` (white), the brand guide's
///   mono-reverse, for the mark on the brand band.
abstract final class BrandColours {
  static Map<String, Color> logo(InkColors c, Brightness brightness) =>
      brightness == Brightness.light
      ? {'main': c.companion, 'second': c.companion, 'text': c.ink}
      : {'main': c.ink, 'second': c.accent, 'text': c.ink};

  static Map<String, Color> reverse(InkColors c) => {
    'main': c.onBrand,
    'second': c.onBrand,
  };

  static Map<String, Color> tile(InkColors c) => {
    'bg': c.companion,
    'main': c.onCompanion,
    'second': c.accent,
  };
}

/// Logo sizes.
abstract final class BrandSize {
  /// The lockup on the sign-in and first-run screens.
  static const lockupHeight = 40.0;

  /// The lockup in the admin sidebar.
  static const lockupSmall = 32.0;

  /// The lockup at the top of a root page's header (the brand minimum for
  /// a lockup is 24).
  static const header = 32.0;

  /// The mark alone, beside the back button on a pushed page: the brand
  /// guide's preferred minimum for the mark.
  static const mark = 24.0;

  /// The app tile while the app starts (the native launch image's size).
  static const tile = 96.0;

  static double lockupWidth(double height) => height * BrandArt.lockupAspect;
}

/// [template] with every `{role}` replaced by its colour as `#RRGGBB`.
String fillBrandArt(String template, Map<String, Color> colours) {
  var svg = template;
  for (final e in colours.entries) {
    svg = svg.replaceAll('{${e.key}}', brandHex(e.value));
  }
  return svg;
}

/// `#RRGGBB` (opaque) for [c].
String brandHex(Color c) {
  String two(double v) =>
      (v * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
  return '#${two(c.r)}${two(c.g)}${two(c.b)}'.toUpperCase();
}
