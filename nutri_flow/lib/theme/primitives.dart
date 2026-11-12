import 'package:flutter/painting.dart';

/// Tier 1 — raw colour values, and the ONLY file in the app that may hold a
/// colour literal.
///
/// Named by what the value *is* (hue family + approximate lightness × 100),
/// never by rank or role: `slate96` is a near-white slate in both themes,
/// while "surface" is a decision made in [tokens.dart]. Widgets never read
/// this file; they read the semantic slots on `AppPalette`.
///
/// Direction B, "Consultation Room": cool neutrals biased toward the logo's
/// blue, one deep-blue accent taken from the N of the mark. Every pairing
/// used by `AppPalette` is checked for WCAG AA in
/// `test/theme_contrast_test.dart`.
abstract final class Primitives {
  // Cool neutral ramp (light end).
  static const white = Color(0xFFFFFFFF);
  static const slate96 = Color(0xFFF2F4F7);
  static const slate93 = Color(0xFFE9EDF2);
  static const slate90 = Color(0xFFDEE3EA);
  static const slate57 = Color(0xFF7A8592);
  static const slate42 = Color(0xFF55616E);
  static const slate13 = Color(0xFF15202B);

  // Cool neutral ramp (dark end).
  static const night07 = Color(0xFF0F1419);
  static const night12 = Color(0xFF161D24);
  static const night16 = Color(0xFF1D252E);
  static const night21 = Color(0xFF26303A);
  static const night47 = Color(0xFF66727F);
  static const night68 = Color(0xFF9AA6B3);
  static const night92 = Color(0xFFE5EAF0);

  // Accent — the deep blue of the logo's N, and its raised-luminance twin
  // for dark surfaces.
  static const blue42 = Color(0xFF1F5FA6);
  static const blue94 = Color(0xFFE4EDF8);
  static const blue70 = Color(0xFF79AEE8);
  static const blue17 = Color(0xFF16263A);
  static const blue10 = Color(0xFF0B1828);

  // State colours. Never decoration; always paired with an icon and words.
  static const red40 = Color(0xFFB42318);
  static const red95 = Color(0xFFFCEBEA);
  static const red70 = Color(0xFFF2877D);
  static const red18 = Color(0xFF3A1A18);
  static const amber38 = Color(0xFF8A5300);
  static const amber95 = Color(0xFFFBF1E2);
  static const amber72 = Color(0xFFE0A85A);
  static const amber18 = Color(0xFF33250F);
  static const green40 = Color(0xFF22704A);
  static const green95 = Color(0xFFE6F3EC);
  static const green74 = Color(0xFF7CC59A);
  static const green17 = Color(0xFF14291D);

  // Shadow and scrim bases (alpha is applied in tokens.dart).
  static const ink = Color(0xFF15202B);
  static const black = Color(0xFF000000);
  static const transparent = Color(0x00000000);
}
