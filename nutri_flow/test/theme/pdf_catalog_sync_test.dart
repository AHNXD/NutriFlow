import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_layout.dart';
import 'package:nutri_flow/theme/pdf_theme.dart';

/// The app's PDF catalogs against the PDF service's: the ids the app
/// stores in `plans.theme` / `plans.pdf_layout` must be ones the service
/// renders, in the colours the app shows. Read from the Python sources
/// themselves, so neither side can drift.
void main() {
  final backend = Directory('../NutriFlow-backend/app');
  String source(String file) =>
      File('${backend.path}/$file').readAsStringSync();

  final palette = {
    for (final m in RegExp(
      r'"(\w+)": "(#[0-9A-Fa-f]{6})"',
    ).allMatches(source('pdf_palettes.py')))
      m[1]!: m[2]!.toUpperCase(),
  };

  final themesPy = source('themes.py');
  final themesBody = _block(themesPy, 'THEMES');
  final themes = <String, Map<String, String>>{
    for (final m in RegExp(
      r'^    "(\w+)": \{(.*?)^    \}',
      multiLine: true,
      dotAll: true,
    ).allMatches(themesBody))
      m[1]!: {
        for (final f in RegExp(
          r'"(primary|secondary)": (?:"(#[0-9A-Fa-f]{6})"|PALETTE\["(\w+)"\])',
        ).allMatches(m[2]!))
          f[1]!: (f[2] ?? palette[f[3]]!).toUpperCase(),
      },
  };
  final offered = [
    for (final m in RegExp(r'"(\w+)"').allMatches(
      RegExp(
        r'^OFFERED_THEMES[^=\n]*=\s*\(([^)]*)\)',
        multiLine: true,
      ).firstMatch(themesPy)![1]!,
    ))
      m[1]!,
  ];

  final layoutsPy = source('layouts.py');
  final layouts = [
    for (final m in RegExp(
      r'^    "(\w+)": \{',
      multiLine: true,
    ).allMatches(_block(layoutsPy, 'LAYOUTS')))
      m[1]!,
  ];

  String hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}'
          .toUpperCase();

  test('the Python sources were read', () {
    expect(palette, contains('companion'));
    expect(themes, isNotEmpty);
    expect(offered, isNotEmpty);
    expect(layouts, isNotEmpty);
  });

  test('every theme the service renders is in the app, same colours', () {
    expect(PdfThemes.all.map((t) => t.id).toSet(), themes.keys.toSet());
    for (final t in PdfThemes.all) {
      expect(hex(t.primary), themes[t.id]!['primary'], reason: t.id);
      expect(hex(t.secondary), themes[t.id]!['secondary'], reason: t.id);
    }
  });

  test('the offered colours, in order, the brand first and the default', () {
    expect(PdfThemes.offered.map((t) => t.id).toList(), offered);
    expect(offered.first, PdfThemes.defaultId);
    expect(_string(themesPy, 'DEFAULT_THEME'), PdfThemes.defaultId);
    expect(PdfThemes.byId('no-such-theme').id, PdfThemes.defaultId);
  });

  test('the brand theme is the app palette: Forest with the brand green', () {
    expect(hex(PdfThemes.nutriflow.primary), palette['companion']);
    expect(hex(PdfThemes.nutriflow.secondary), palette['accent']);
  });

  test('the offered colours fit the brand guide: no blue, white text on '
      'them reads at 4.5:1', () {
    for (final t in PdfThemes.offered) {
      expect(_isBlue(t.primary), isFalse, reason: t.id);
      expect(_isBlue(t.secondary), isFalse, reason: t.id);
      expect(
        _contrast(const Color(0xFFFFFFFF), t.primary),
        greaterThanOrEqualTo(4.5),
        reason: t.id,
      );
    }
  });

  test('every design, in the service order, the brand design first', () {
    expect(PdfLayouts.all.map((l) => l.id).toList(), layouts);
    expect(layouts.first, PdfLayouts.defaultId);
    expect(_string(layoutsPy, 'DEFAULT_LAYOUT'), PdfLayouts.fallbackId);
  });

  test('a new plan starts in Fresh Ink and the brand colour', () {
    const plan = Plan(id: 'p', patientName: 'x', dietitianName: 'y');
    expect(plan.pdfLayout, PdfLayouts.defaultId);
    expect(plan.theme, PdfThemes.defaultId);
    expect(brandPdfThemeId, PdfThemes.defaultId);
    final read = Plan.fromMap(const {'id': 'p'});
    expect(read.pdfLayout, PdfLayouts.defaultId);
    expect(read.theme, PdfThemes.defaultId);
  });
}

/// The body of the top-level dict `name = {...}` (up to its closing brace
/// at the start of a line).
String _block(String source, String name) {
  final start = RegExp(
    '^$name\\b[^=]*= \\{',
    multiLine: true,
  ).firstMatch(source)!.end;
  return source.substring(start, source.indexOf('\n}', start));
}

/// The value of the top-level `name = "value"`.
String _string(String source, String name) => RegExp(
  '^$name(?::[^=]*)? = "(\\w+)"',
  multiLine: true,
).firstMatch(source)![1]!;

/// The brand test's rule: HSL hue 181–300° with a visible tint.
bool _isBlue(Color c) {
  final channels = [c.r, c.g, c.b];
  final spread =
      (channels.reduce((a, b) => a > b ? a : b) -
          channels.reduce((a, b) => a < b ? a : b)) *
      255;
  final hue = HSLColor.fromColor(c).hue;
  return spread >= 1.5 && hue > 180 && hue <= 300;
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final (hi, lo) = la > lb ? (la, lb) : (lb, la);
  return (hi + 0.05) / (lo + 0.05);
}
