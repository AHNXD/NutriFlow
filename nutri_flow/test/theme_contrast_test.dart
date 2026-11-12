import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/theme/app_theme.dart';

/// WCAG 2.x contrast ratio between two opaque colours.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final (name, p) in [
    ('light', AppPalette.light),
    ('dark', AppPalette.dark),
  ]) {
    group('$name palette meets WCAG AA', () {
      // Body text (4.5:1) on every surface it can sit on.
      final surfaces = {
        'canvas': p.canvas,
        'surface': p.surface,
        'sunken': p.sunken,
      };
      final texts = {
        'ink': p.ink,
        'inkMuted': p.inkMuted,
        'accent': p.accent,
        'danger': p.danger,
        'warning': p.warning,
        'success': p.success,
      };
      for (final s in surfaces.entries) {
        for (final t in texts.entries) {
          test('${t.key} on ${s.key}', () {
            expect(contrast(t.value, s.value), greaterThanOrEqualTo(4.5));
          });
        }
      }

      test('text on filled accent and danger', () {
        expect(contrast(p.onAccent, p.accent), greaterThanOrEqualTo(4.5));
        expect(contrast(p.onDanger, p.danger), greaterThanOrEqualTo(4.5));
      });

      test('text on tinted fills', () {
        expect(contrast(p.accent, p.accentWeak), greaterThanOrEqualTo(4.5));
        expect(contrast(p.ink, p.accentWeak), greaterThanOrEqualTo(4.5));
        expect(contrast(p.danger, p.dangerWeak), greaterThanOrEqualTo(4.5));
        expect(contrast(p.warning, p.warningWeak), greaterThanOrEqualTo(4.5));
        expect(contrast(p.success, p.successWeak), greaterThanOrEqualTo(4.5));
      });

      test('snack bars and tooltips', () {
        expect(
          contrast(p.onInverseSurface, p.inverseSurface),
          greaterThanOrEqualTo(4.5),
        );
      });

      // Control edges and meaningful non-text UI (3:1).
      test('control border on every surface', () {
        for (final s in surfaces.values) {
          expect(contrast(p.border, s), greaterThanOrEqualTo(3.0));
        }
      });

      test('focus ring and accent against the canvas', () {
        expect(contrast(p.accent, p.canvas), greaterThanOrEqualTo(3.0));
      });
    });
  }

  test('both themes carry every extension', () {
    for (final b in Brightness.values) {
      final t = buildAppTheme(b);
      expect(t.extension<AppPalette>(), isNotNull);
      expect(t.extension<AppMetrics>(), isNotNull);
      expect(t.extension<AppMotion>(), isNotNull);
      expect(t.extension<AppNumberStyles>(), isNotNull);
    }
  });

  test('type scale uses three weights and nothing under 12', () {
    final t = buildAppTheme(Brightness.light).textTheme;
    final styles = [
      t.displayLarge,
      t.displayMedium,
      t.displaySmall,
      t.headlineLarge,
      t.headlineMedium,
      t.headlineSmall,
      t.titleLarge,
      t.titleMedium,
      t.titleSmall,
      t.bodyLarge,
      t.bodyMedium,
      t.bodySmall,
      t.labelLarge,
      t.labelMedium,
      t.labelSmall,
    ].nonNulls;
    final weights = styles.map((s) => s.fontWeight).toSet();
    expect(weights, {FontWeight.w400, FontWeight.w500, FontWeight.w600});
    for (final s in styles) {
      expect(s.fontSize, greaterThanOrEqualTo(12));
    }
  });
}
