import 'package:flutter/painting.dart';

/// Tier 1 of "Fresh Ink": raw values, named by hue and measured WCAG
/// relative lightness (×100, rounded). Only files in `lib/ui_v2/theme/` may
/// read these; widgets read the semantic slots in `ink_tokens.dart`.
///
/// Every text/background pairing is asserted ≥ 4.5:1 in
/// `test/ui_v2/ink_contrast_test.dart`. Where a brand hue failed as text,
/// its lightness was moved and the hue kept (the `*Text` variants).
abstract final class InkPrimitives {
  // Paper (light) neutrals.
  static const paper88 = Color(0xFFF5F1E8); // background
  static const paper100 = Color(0xFFFFFFFF); // surface
  static const paper81 = Color(0xFFEDE8DC); // sunken: inputs, track
  static const paper72 = Color(0xFFDDD8CD); // hairline

  // Ink (dark) neutrals.
  static const ink01 = Color(0xFF0D1412); // background
  static const ink01Surface = Color(0xFF162019); // surface
  static const ink02 = Color(0xFF1D2A23); // sunken
  static const ink03 = Color(0xFF26332C); // hairline / raised
  static const ink015 = Color(0xFF12201B); // ink text on paper; inverse bar
  static const mist89 = Color(0xFFEEF3EF); // ink text on dark

  // Muted text, solved for 4.5:1 on both backgrounds of its theme.
  static const sage17 = Color(0xFF5B6A63); // muted on paper and sunken
  static const sage33 = Color(0xFF8E9C95); // muted on ink
  static const sage45 = Color(0xFFA9B6AF); // muted on brand / inverse

  // Brand and accent.
  static const forest06 = Color(0xFF1E4B3C); // brand
  static const forest04 = Color(0xFF163A2E); // brand gradient foot
  static const lime78 = Color(0xFFC6F25B); // accent

  // Macros: fills (charts, dots, art blocks).
  static const protein30 = Color(0xFFFF6A45);
  static const carbs53 = Color(0xFFF4B63A);
  static const fat34 = Color(0xFF3FA7E0);
  static const fiber36 = Color(0xFF2FB5A0);

  // Macros as text on paper: same hue, lightness lowered to 4.5:1.
  static const protein17 = Color(0xFFD12A00);
  static const carbs17 = Color(0xFF926408);
  static const fat17 = Color(0xFF1A73A4);
  static const fiber17 = Color(0xFF1F786A);

  // Danger.
  static const danger16 = Color(0xFFC63825); // fill (white text 5.0:1)
  static const danger25 = Color(0xFFDE5E4D); // text on ink

  static const black = Color(0xFF000000);
}
