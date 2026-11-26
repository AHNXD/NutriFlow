import 'package:flutter/material.dart';

/// One PDF color theme. Keep this catalog in sync with the Python side —
/// `NutriFlow-backend/app/themes.py` — same `id`s, same hex values, since
/// the `id` is what gets stored in `plans.theme` and sent to the PDF
/// service to pick the matching CSS palette. Its display name is
/// `PdfThemeLabel.label` in `lib/l10n/app_labels.dart`.
/// `test/theme/pdf_catalog_sync_test.dart` parses the Python files and
/// fails on any difference.
class PdfTheme {
  const PdfTheme({
    required this.id,
    required this.primary,
    required this.secondary,
  });
  final String id;
  final Color primary;
  final Color secondary;
}

class PdfThemes {
  PdfThemes._();

  /// The brand: Forest (white text on it passes 4.5:1) with the brand
  /// green as its accent. The backend builds it from `pdf_palettes.PALETTE`
  /// (generated from the same seeds as `ink_palettes.dart`).
  static const nutriflow = PdfTheme(
    id: 'nutriflow',
    primary: Color(0xFF1A7053),
    secondary: Color(0xFF2FD8A0),
  );

  static const terracotta = PdfTheme(
    id: 'terracotta',
    primary: Color(0xFFA84A2E),
    secondary: Color(0xFFE3936F),
  );

  static const amber = PdfTheme(
    id: 'amber',
    primary: Color(0xFF8F5F0A),
    secondary: Color(0xFFC9A66B),
  );

  static const berry = PdfTheme(
    id: 'berry',
    primary: Color(0xFF9B2F62),
    secondary: Color(0xFFDA7DA6),
  );

  /// A green-tinted grey: the brand has no blue, blue-greys included.
  static const graphite = PdfTheme(
    id: 'graphite',
    primary: Color(0xFF45514B),
    secondary: Color(0xFF8D9A93),
  );

  // Older palettes. Plans made with them still render in them, but they
  // are no longer offered (blue, or white text on them fails 4.5:1).

  static const emerald = PdfTheme(
    id: 'emerald',
    primary: Color(0xFF0F9D75),
    secondary: Color(0xFF14B8A6),
  );

  static const ocean = PdfTheme(
    id: 'ocean',
    primary: Color(0xFF0284C7),
    secondary: Color(0xFF38BDF8),
  );

  static const sunset = PdfTheme(
    id: 'sunset',
    primary: Color(0xFFEA580C),
    secondary: Color(0xFFF472B6),
  );

  static const orchid = PdfTheme(
    id: 'orchid',
    primary: Color(0xFF4F46E5),
    secondary: Color(0xFFA855F7),
  );

  static const rose = PdfTheme(
    id: 'rose',
    primary: Color(0xFFE11D48),
    secondary: Color(0xFFFB7185),
  );

  static const gold = PdfTheme(
    id: 'gold',
    primary: Color(0xFFD97706),
    secondary: Color(0xFFFBBF24),
  );

  static const sand = PdfTheme(
    id: 'sand',
    primary: Color(0xFFC2643F),
    secondary: Color(0xFFE4A57D),
  );

  static const charcoal = PdfTheme(
    id: 'charcoal',
    primary: Color(0xFF3F4A5A),
    secondary: Color(0xFF7A889B),
  );

  /// The colours a dietitian can pick, the brand first (the default).
  /// Mirrors `OFFERED_THEMES` in `themes.py`, in the same order.
  static const List<PdfTheme> offered = [
    nutriflow,
    terracotta,
    amber,
    berry,
    graphite,
  ];

  /// Every theme the PDF service still renders, in `THEMES` order.
  static const List<PdfTheme> all = [
    ...offered,
    emerald,
    ocean,
    sunset,
    orchid,
    rose,
    gold,
    sand,
    charcoal,
  ];

  /// New plans, and the fallback for an unknown id (`DEFAULT_THEME`).
  static const defaultId = 'nutriflow';

  static bool isOffered(String id) => offered.any((t) => t.id == id);

  static PdfTheme byId(String id) =>
      all.firstWhere((t) => t.id == id, orElse: () => nutriflow);
}
