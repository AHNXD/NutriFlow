import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/data/providers/session_gate_observer.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_layout.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_thumbnails.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/services/haptics.dart';
import 'package:nutri_flow/services/pdf_style_store.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/theme/pdf_theme.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// Opens the export sheet for [planId]: the design and colour first, then
/// Generate. True once Generate has saved the choice to the plan (the
/// caller then builds the PDF); false when the sheet was closed before
/// Generate, which saves nothing.
Future<bool> showPdfExportSheet(
  BuildContext context, {
  required String planId,
}) async {
  final generating = _Generating();
  final generate = await showInkSheet<bool>(
    context,
    fullHeight: true,
    builder: (_) => _PdfExportSheet(planId: planId, generating: generating),
  );
  if (generate != null) return generate;
  // Null is a dismissal. Back and the barrier are held while Generate
  // saves, but a swipe still closes the sheet: a save already under way
  // then decides, so a saved design is always the one generated.
  return await generating.save ?? false;
}

/// The save Generate started, if any, for [showPdfExportSheet] to wait on
/// when the sheet is swiped away during it. Completes with true once the
/// choice is saved, false when the save failed.
class _Generating {
  Future<bool>? save;
}

/// What the sheet starts on: the last choice made on this device while
/// it is still offered, else the plan's own design and colour when
/// offered, else Fresh Ink in the brand colour. Design and colour are
/// resolved apart, so an old plan's retired colour does not discard its
/// design.
PdfStyleChoice initialPdfStyle({required Plan plan, PdfStyleChoice? last}) {
  String pick(List<String?> ids, bool Function(String) offered, String or) =>
      ids.whereType<String>().where(offered).firstOrNull ?? or;
  return PdfStyleChoice(
    layoutId: pick(
      [last?.layoutId, plan.pdfLayout],
      PdfLayouts.isOffered,
      PdfLayouts.defaultId,
    ),
    themeId: pick(
      [last?.themeId, plan.theme],
      PdfThemes.isOffered,
      PdfThemes.defaultId,
    ),
  );
}

class _PdfExportSheet extends ConsumerStatefulWidget {
  const _PdfExportSheet({required this.planId, required this.generating});

  final String planId;
  final _Generating generating;

  @override
  ConsumerState<_PdfExportSheet> createState() => _PdfExportSheetState();
}

class _PdfExportSheetState extends ConsumerState<_PdfExportSheet> {
  /// The choice on screen; set from [initialPdfStyle] once the plan is
  /// known. [_theme] is the colour for the designs that take one: Fresh
  /// Ink keeps it while showing (and saving) the brand colour.
  String? _layout;
  String? _theme;
  late bool _watermark;

  /// Print the patient's measurements summary after the cover. Plan
  /// data, so it starts from the plan, never from the device.
  late bool _measurements;

  /// Whether the plan is linked to a patient record (whose measurements
  /// could be printed).
  bool _hasPatient = false;

  bool _saving = false;

  /// The last Generate's failed save, shown in the sheet with a retry.
  Exception? _saveError;

  void _startFrom(Plan plan) {
    if (_layout != null) return;
    final start = initialPdfStyle(
      plan: plan,
      last: ref.read(lastPdfStyleProvider),
    );
    _layout = start.layoutId;
    _theme = start.themeId;
    _watermark = plan.logoWatermark;
    _hasPatient = plan.patientId != null;
    _measurements = plan.pdfMeasurements && _hasPatient;
  }

  /// Returns void on purpose: a tap must never hold the save's Future.
  /// [_save] reports its own failure and never throws.
  void _generate() {
    if (_saving) return;
    final save = _save();
    widget.generating.save = save;
    unawaited(save);
  }

  /// True once the choice is saved (and remembered), false when the save
  /// failed. Either way the sheet, if still open, says so itself.
  Future<bool> _save() async {
    final navigator = Navigator.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final plan = ref.read(planDetailProvider(widget.planId).notifier);
    final last = ref.read(lastPdfStyleProvider.notifier);
    final layout = PdfLayouts.byId(_layout!);
    final theme = _theme!;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await plan.updatePdfStyle(
        layout: layout.id,
        theme: layout.themeFor(theme),
        logoWatermark: _watermark,
        measurements: _measurements,
      );
    } on Exception catch (e) {
      debugLog('pdf export: style save failed: ${e.runtimeType}');
      recheckOnGateError(container, e);
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = e;
        });
      }
      return false;
    }
    last.remember(PdfStyleChoice(layoutId: layout.id, themeId: theme));
    commitHaptic();
    if (mounted) navigator.pop(true);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final detail = ref.watch(planDetailProvider(widget.planId));
    final plan = detail.valueOrNull?.plan;
    if (plan != null) _startFrom(plan);
    final ready = _layout != null;
    // While Generate saves, back and the barrier wait for it: the sheet
    // then closes on its own, into the new file.
    return PopScope(
      canPop: !_saving,
      child: InkSheetScaffold(
        title: l10n.pdfExportTitle,
        subtitle: l10n.pdfExportSubtitle,
        primary: InkButton(
          label: l10n.pdfGenerate,
          icon: InkIcons.file,
          expand: true,
          busy: _saving,
          onPressed: ready && !_saving ? _generate : null,
        ),
        children: switch (detail) {
          _ when ready => _choices(context, l10n),
          AsyncError(:final error) => [
            InkErrorInline(
              title: l10n.pdfPlanLoadFailed,
              error: error,
              onRetry: () => ref.invalidate(planDetailProvider(widget.planId)),
            ),
          ],
          _ => const [DelayedReveal(child: _ChoicesSkeleton())],
        },
      ),
    );
  }

  List<Widget> _choices(BuildContext context, AppLocalizations l10n) {
    final t = context.type;
    final c = context.ink;
    final layout = PdfLayouts.byId(_layout!);
    final theme = _theme!;
    final shown = layout.themeFor(theme);
    final thumbnails = ref.watch(pdfThumbnailsProvider).valueOrNull;
    // The choice is fixed once Generate is saving it: a tap then would
    // show a design that is not the one saved.
    void pick({String? layoutId, String? themeId}) {
      if (_saving) return;
      setState(() {
        _layout = layoutId ?? _layout;
        _theme = themeId ?? _theme;
        _saveError = null;
      });
    }

    return [
      Semantics(
        header: true,
        child: Text(l10n.pdfTemplateHeading, style: t.section),
      ),
      const SizedBox(height: InkSpace.s3),
      _TemplateGrid(
        children: [
          for (final d in PdfLayouts.all)
            _TemplateCard(
              key: ValueKey('pdf-template-${d.id}'),
              layout: d,
              asset: thumbnails?.assetFor(d, theme),
              selected: d.id == layout.id,
              onTap: _saving ? null : () => pick(layoutId: d.id),
            ),
        ],
      ),
      const SizedBox(height: InkSpace.s5),
      Semantics(
        header: true,
        child: Text(l10n.pdfColourHeading, style: t.section),
      ),
      const SizedBox(height: InkSpace.s3),
      Wrap(
        spacing: InkSpace.s3,
        runSpacing: InkSpace.s3,
        children: [
          for (final p in PdfThemes.offered)
            _Swatch(
              key: ValueKey('pdf-colour-${p.id}'),
              theme: p,
              selected: p.id == shown,
              enabled: !layout.hasFixedColours || p.id == shown,
              onTap: _saving ? null : () => pick(themeId: p.id),
            ),
        ],
      ),
      if (layout.hasFixedColours)
        Padding(
          padding: const EdgeInsetsDirectional.only(top: InkSpace.s2),
          child: Text(
            l10n.pdfFreshInkFixedColours,
            style: t.caption.copyWith(color: c.inkMuted),
          ),
        ),
      const SizedBox(height: InkSpace.s5),
      Semantics(
        header: true,
        child: Text(l10n.pdfPlanOptionsHeading, style: t.section),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: _watermark,
        onChanged: _saving
            ? null
            : (v) => setState(() {
                _watermark = v;
                _saveError = null;
              }),
        title: Text(l10n.pdfWatermark, style: t.bodyStrong),
        subtitle: Text(
          l10n.pdfWatermarkSubtitle,
          style: t.caption.copyWith(color: c.inkMuted),
        ),
      ),
      SwitchListTile(
        key: const ValueKey('pdf-measurements'),
        contentPadding: EdgeInsets.zero,
        value: _measurements,
        onChanged: _saving || !_hasPatient
            ? null
            : (v) => setState(() {
                _measurements = v;
                _saveError = null;
              }),
        title: Text(l10n.pdfMeasurements, style: t.bodyStrong),
        subtitle: Text(
          _hasPatient
              ? l10n.pdfMeasurementsSubtitle
              : l10n.pdfMeasurementsNoPatient,
          style: t.caption.copyWith(color: c.inkMuted),
        ),
      ),
      if (_saveError case final error?) ...[
        const SizedBox(height: InkSpace.s3),
        InkErrorInline(
          title: l10n.pdfDesignSaveFailed,
          error: error,
          onRetry: _generate,
        ),
      ],
    ];
  }
}

/// Two cards a row on a phone, three on a wide sheet; one with large text
/// on a narrow screen, so a design's name and line are never squeezed.
class _TemplateGrid extends StatelessWidget {
  const _TemplateGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final minWidth = largeText(context) ? 220.0 : 130.0;
    return LayoutBuilder(
      builder: (context, box) {
        final columns = (box.maxWidth / minWidth).floor().clamp(1, 3);
        const gap = InkSpace.s3;
        final width = (box.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

/// One design: its cover and first day page as the real templates print
/// them (in the colour now chosen), its name and its line.
class _TemplateCard extends StatelessWidget {
  const _TemplateCard({
    required this.layout,
    required this.asset,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final PdfLayout layout;
  final String? asset;
  final bool selected;

  /// Null while Generate saves: the choice is fixed then.
  final VoidCallback? onTap;

  /// The thumbnails' canvas: two A4 pages side by side with a margin
  /// ([PdfThumbnails.width] x [PdfThumbnails.height] px). Drawn whole
  /// ([BoxFit.contain]), never cropped.
  static const double _aspect = PdfThumbnails.width / PdfThumbnails.height;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final fg = selected ? c.onSelected : c.ink;
    final placeholder = ColoredBox(
      color: c.surface,
      child: Center(child: InkIcon(InkIcons.file, color: c.inkMuted)),
    );
    // One node: the design's name and line, a button, and whether it is
    // the one chosen.
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: InkTile.card(
          tone: selected ? InkTileTone.selected : InkTileTone.sunken,
          padding: const EdgeInsetsDirectional.all(InkSpace.s2),
          onTap: onTap,
          semanticLabel: [
            layout.label(l10n),
            layout.description(l10n),
            if (selected) l10n.pdfSelected,
          ].join('. '),
          child: ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(
                  aspectRatio: _aspect,
                  child: ClipRRect(
                    borderRadius: InkSpace.innerRadius,
                    child: switch (asset) {
                      final path? => LayoutBuilder(
                        builder: (context, box) => Image.asset(
                          path,
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                          cacheWidth:
                              (box.maxWidth *
                                      MediaQuery.devicePixelRatioOf(context))
                                  .ceil(),
                          errorBuilder: (_, _, _) => placeholder,
                        ),
                      ),
                      null => placeholder,
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    InkSpace.s1,
                    InkSpace.s2,
                    InkSpace.s1,
                    InkSpace.s1,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              layout.label(l10n),
                              style: t.bodyStrong.copyWith(color: fg),
                            ),
                          ),
                          if (selected)
                            InkIcon(
                              InkIcons.check,
                              color: c.selectedMark,
                              size: InkSpace.iconSmall,
                            ),
                        ],
                      ),
                      Text(
                        layout.description(l10n),
                        style: t.caption.copyWith(
                          color: selected
                              ? c.onSelected.withValues(alpha: 0.75)
                              : c.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One colour. Disabled (faded, not tappable) while Fresh Ink, which
/// prints in the brand colour only, is the design.
class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.theme,
    required this.selected,
    required this.enabled,
    required this.onTap,
    super.key,
  });

  final PdfTheme theme;
  final bool selected;
  final bool enabled;

  /// Null while Generate saves: the choice is fixed then.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: theme.label(l10n),
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : 0.35,
        child: InkWell(
          customBorder: const RoundedRectangleBorder(
            borderRadius: InkSpace.innerRadius,
          ),
          onTap: enabled && !selected ? onTap : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: InkSpace.hit),
            child: Column(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: theme.primary,
                    border: Border.all(
                      color: selected ? c.ink : c.hairline,
                      width: selected ? 3 : 1,
                    ),
                  ),
                  child: selected
                      ? Center(child: InkIcon(InkIcons.check, color: c.onBrand))
                      : null,
                ),
                const SizedBox(height: InkSpace.s1),
                Text(
                  theme.label(l10n),
                  style: selected ? t.captionStrong : t.caption,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// While the plan loads: the grid and the swatches, shaped as they come.
class _ChoicesSkeleton extends StatelessWidget {
  const _ChoicesSkeleton();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Skeleton(width: 120, height: 20),
      const SizedBox(height: InkSpace.s3),
      _TemplateGrid(
        children: [
          for (var i = 0; i < PdfLayouts.all.length; i++)
            const AspectRatio(
              aspectRatio: _TemplateCard._aspect * 0.8,
              child: Skeleton(radius: InkSpace.cardRadius),
            ),
        ],
      ),
    ],
  );
}
