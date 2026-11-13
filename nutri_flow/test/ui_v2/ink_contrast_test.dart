import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/ui_v2/theme/ink_tokens.dart';

double _ratio(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// Every text/background pair Fresh Ink draws, in both themes, at WCAG AA
/// (4.5:1). Non-text marks (bars, dots) are not listed.
void main() {
  for (final (name, c) in [
    ('light', InkColors.light),
    ('dark', InkColors.dark),
  ]) {
    final pairs = <String, (Color, Color)>{
      'ink/canvas': (c.ink, c.canvas),
      'ink/surface': (c.ink, c.surface),
      'ink/sunken': (c.ink, c.sunken),
      'muted/canvas': (c.inkMuted, c.canvas),
      'muted/surface': (c.inkMuted, c.surface),
      'muted/sunken': (c.inkMuted, c.sunken),
      'onBrand/brand': (c.onBrand, c.brand),
      'onBrandMuted/brand': (c.onBrandMuted, c.brand),
      'accent/brand': (c.accent, c.brand),
      'onPrimary/primary': (c.onPrimary, c.primary),
      'onAccent/accent': (c.onAccent, c.accent),
      'onInverse/inverse': (c.onInverse, c.inverse),
      'onInverseMuted/inverse': (c.onInverseMuted, c.inverse),
      'accent/inverse': (c.accent, c.inverse),
      'onSelected/selected': (c.onSelected, c.selected),
      'onDanger/danger': (c.onDanger, c.danger),
      'dangerText/canvas': (c.dangerText, c.canvas),
      'dangerText/surface': (c.dangerText, c.surface),
      'proteinText/surface': (c.proteinText, c.surface),
      'carbsText/surface': (c.carbsText, c.surface),
      'fatText/surface': (c.fatText, c.surface),
      'fiberText/surface': (c.fiberText, c.surface),
      'proteinText/canvas': (c.proteinText, c.canvas),
      'carbsText/canvas': (c.carbsText, c.canvas),
      'fatText/canvas': (c.fatText, c.canvas),
    };
    for (final MapEntry(key: pair, value: (fg, bg)) in pairs.entries) {
      test('$name $pair ≥ 4.5:1', () {
        expect(_ratio(fg, bg), greaterThanOrEqualTo(4.5), reason: pair);
      });
    }
  }
}
