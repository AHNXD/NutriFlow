import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/pdf_theme.dart';

/// One PDF design template. Keep this catalog in sync with the Python side
/// — `NutriFlow-backend/app/layouts.py` — same `id`s, since the `id` is what
/// gets stored in `plans.pdf_layout` and picks the template directory the
/// PDF service renders (`app/templates/layouts/<id>/`).
///
/// A layout is the *shape* of the document — page composition, typography,
/// how a meal is drawn. It is independent of the colour palette in
/// [PdfThemes]: every layout but Fresh Ink renders in every theme, so a
/// plan is described by the pair (layout, theme). Fresh Ink is the brand's
/// own design and prints in the brand colours only.
///
/// Its display name and description are resolved from [AppLocalizations]
/// by [PdfLayoutLabel], keyed by [id].
class PdfLayout {
  const PdfLayout({required this.id});
  final String id;
}

class PdfLayouts {
  PdfLayouts._();

  /// The app's own design. Its colours are the brand's and never change
  /// with the plan's theme.
  static const freshInk = PdfLayout(id: freshInkLayoutId);

  static const aurora = PdfLayout(id: 'aurora');

  static const editorial = PdfLayout(id: 'editorial');

  static const minimal = PdfLayout(id: 'minimal');

  static const bloom = PdfLayout(id: 'bloom');

  static const noir = PdfLayout(id: 'noir');

  /// Every design, in `LAYOUTS` order: the brand's own first.
  static const List<PdfLayout> all = [
    freshInk,
    aurora,
    editorial,
    minimal,
    bloom,
    noir,
  ];

  /// New plans, and the design the export sheet starts on when nothing
  /// else is known.
  static const String defaultId = freshInkLayoutId;

  /// What the PDF service renders for an id it does not know
  /// (`DEFAULT_LAYOUT` in `layouts.py`).
  static const fallbackId = 'aurora';

  static bool isOffered(String id) => all.any((l) => l.id == id);

  static PdfLayout byId(String id) =>
      all.firstWhere((l) => l.id == id, orElse: () => aurora);
}

extension PdfLayoutColour on PdfLayout {
  /// Fresh Ink prints in the brand's colours only (the brand guide), so
  /// the colour it is shown and saved in is always the brand theme.
  bool get hasFixedColours => id == freshInkLayoutId;

  /// The theme this design prints in when [chosen] is picked.
  String themeFor(String chosen) =>
      hasFixedColours ? PdfThemes.defaultId : chosen;
}

/// What a design is called, and what it looks like, in the app's language.
extension PdfLayoutLabel on PdfLayout {
  String label(AppLocalizations l10n) => switch (id) {
    freshInkLayoutId => l10n.pdfLayoutFreshInk,
    'editorial' => l10n.pdfLayoutEditorial,
    'minimal' => l10n.pdfLayoutMinimal,
    'bloom' => l10n.pdfLayoutBloom,
    'noir' => l10n.pdfLayoutNoir,
    _ => l10n.pdfLayoutAurora,
  };

  String description(AppLocalizations l10n) => switch (id) {
    freshInkLayoutId => l10n.pdfLayoutFreshInkDescription,
    'editorial' => l10n.pdfLayoutEditorialDescription,
    'minimal' => l10n.pdfLayoutMinimalDescription,
    'bloom' => l10n.pdfLayoutBloomDescription,
    'noir' => l10n.pdfLayoutNoirDescription,
    _ => l10n.pdfLayoutAuroraDescription,
  };
}
