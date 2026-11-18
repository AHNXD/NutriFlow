import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';

/// One PDF design template. Keep this catalog in sync with the Python side
/// — `NutriFlow-backend/app/layouts.py` — same `id`s, since the `id` is what
/// gets stored in `plans.pdf_layout` and picks the template directory the
/// PDF service renders (`app/templates/layouts/<id>/`).
///
/// A layout is the *shape* of the document — page composition, typography,
/// how a meal is drawn. It is independent of the colour palette in
/// [PdfThemes]: every layout renders in every theme, so a plan is described
/// by the pair (layout, theme).
///
/// Its display name and description are resolved from [AppLocalizations]
/// by [PdfLayoutLabel], keyed by [id].
class PdfLayout {
  const PdfLayout({required this.id});
  final String id;
}

class PdfLayouts {
  PdfLayouts._();

  static const aurora = PdfLayout(id: 'aurora');

  static const editorial = PdfLayout(id: 'editorial');

  static const minimal = PdfLayout(id: 'minimal');

  static const bloom = PdfLayout(id: 'bloom');

  static const noir = PdfLayout(id: 'noir');

  static const List<PdfLayout> all = [aurora, editorial, minimal, bloom, noir];

  static const defaultId = 'aurora';

  static PdfLayout byId(String id) =>
      all.firstWhere((l) => l.id == id, orElse: () => aurora);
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
