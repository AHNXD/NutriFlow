import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/theme/ink_palettes.dart';

double _ratio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// sRGB → CIE Lab (D65), for perceptual distance between data colours.
List<double> _lab(Color c) {
  double f(double v) =>
      v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  final r = f(c.r);
  final g = f(c.g);
  final b = f(c.b);
  final x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047;
  final y = 0.2126 * r + 0.7152 * g + 0.0722 * b;
  final z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883;
  double t(double v) =>
      v > 0.008856 ? math.pow(v, 1 / 3).toDouble() : 7.787 * v + 16 / 116;
  return [116 * t(y) - 16, 500 * (t(x) - t(y)), 200 * (t(y) - t(z))];
}

double _deltaE(Color a, Color b) {
  final la = _lab(a);
  final lb = _lab(b);
  return math.sqrt(
    math.pow(la[0] - lb[0], 2) +
        math.pow(la[1] - lb[1], 2) +
        math.pow(la[2] - lb[2], 2),
  );
}

/// Every text/background pair, in both modes, at WCAG
/// AA (4.5:1); and the four macro colours clearly apart from each other
/// and from Brand and Accent.
void main() {
  {
    for (final b in Brightness.values) {
      final c = inkColorsFor(b);
      final name = b.name;
      final pairs = <String, (Color, Color)>{
        'ink/canvas': (c.ink, c.canvas),
        'ink/surface': (c.ink, c.surface),
        'ink/sunken': (c.ink, c.sunken),
        'muted/canvas': (c.inkMuted, c.canvas),
        'muted/surface': (c.inkMuted, c.surface),
        'muted/sunken': (c.inkMuted, c.sunken),
        'onBrand/brand': (c.onBrand, c.brand),
        'onBrand/brandDeep': (c.onBrand, c.brandDeep),
        'onBrandMuted/brand': (c.onBrandMuted, c.brand),
        'onBrandAccent/brand': (c.onBrandAccent, c.brand),
        'onBrandAccent/brandDeep': (c.onBrandAccent, c.brandDeep),
        'onPrimary/primary': (c.onPrimary, c.primary),
        'onAccent/accent': (c.onAccent, c.accent),
        'onInverse/inverse': (c.onInverse, c.inverse),
        'onInverseMuted/inverse': (c.onInverseMuted, c.inverse),
        'accent/inverse': (c.accent, c.inverse),
        'onSelected/selected': (c.onSelected, c.selected),
        'onDanger/danger': (c.onDanger, c.danger),
        'onDisabled/disabled': (c.onDisabled, c.disabled),
        'dangerText/canvas': (c.dangerText, c.canvas),
        'dangerText/surface': (c.dangerText, c.surface),
        'dangerText/sunken': (c.dangerText, c.sunken),
        for (final (m, fg) in [
          ('protein', c.proteinText),
          ('carbs', c.carbsText),
          ('fat', c.fatText),
          ('fiber', c.fiberText),
        ]) ...{
          '${m}Text/canvas': (fg, c.canvas),
          '${m}Text/surface': (fg, c.surface),
        },
      };
      for (final MapEntry(key: pair, value: (fg, bg)) in pairs.entries) {
        test('$name $pair ≥ 4.5:1', () {
          expect(_ratio(fg, bg), greaterThanOrEqualTo(4.5), reason: pair);
        });
      }

      test('$name macros stay distinct (ΔE ≥ 30)', () {
        final data = {
          'protein': c.protein,
          'carbs': c.carbs,
          'fat': c.fat,
          'fiber': c.fiber,
        };
        final against = {...data, 'brand': c.brand, 'accent': c.accent};
        for (final (an, a) in data.entries.map((e) => (e.key, e.value))) {
          for (final (bn, bc) in against.entries.map((e) => (e.key, e.value))) {
            if (an == bn) continue;
            expect(
              _deltaE(a, bc),
              greaterThanOrEqualTo(30),
              reason: '$an vs $bn',
            );
          }
        }
      });

      test('$name dark background is never pure black', () {
        if (b == Brightness.dark) {
          expect(c.canvas, isNot(const Color(0xFF000000)));
          expect(c.canvas.computeLuminance(), greaterThan(0));
        }
      });
    }
  }
}
