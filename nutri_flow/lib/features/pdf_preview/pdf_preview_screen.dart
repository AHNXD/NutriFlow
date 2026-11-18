import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_layout.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_preview_providers.dart';
import 'package:nutri_flow/l10n/app_failures.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/services/pdf_export_service.dart';
import 'package:nutri_flow/services/pdf_share_service.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/theme/pdf_theme.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// The designs v2 offers: its own first, then the existing five.
const _freshInk = PdfLayout(
  id: freshInkLayoutId,
  labelAr: 'حبر طازج',
  descriptionAr: 'هوية التطبيق: غلاف أخضر داكن، أرقام بارزة، وألوان الماكروز',
);
const List<PdfLayout> _designs = [_freshInk, ...PdfLayouts.all];

/// Palettes offered for the older designs. Fresh Ink has a fixed palette.
/// "orchid" is not offered: the design system has no purple. A plan that
/// already uses it keeps it.
final List<PdfTheme> _palettes = [
  for (final t in PdfThemes.all)
    if (t.id != 'orchid') t,
];

/// Pattern: Detail / Record. The plan's PDF exactly as it will be sent,
/// page by page, with Share as the primary action at the bottom and the
/// document's design in a sheet.
class PdfPreviewScreen extends ConsumerWidget {
  const PdfPreviewScreen({required this.planId, super.key});

  final String planId;

  /// [_share] reports a failed share itself, so nothing is left to await.
  void _startShare(
    BuildContext context,
    WidgetRef ref,
    PdfPreviewData data,
    String? name,
  ) =>
      unawaited(_share(context, ref.read(pdfShareServiceProvider), data, name));

  void _openStyle(BuildContext context) => unawaited(
    showInkSheet<void>(
      context,
      fullHeight: true,
      builder: (_) => _StyleSheet(planId: planId),
    ),
  );

  /// A failed share is a local failure (no file access, no share sheet):
  /// said as such, never as the server's.
  Future<void> _share(
    BuildContext context,
    PdfShareService sharer,
    PdfPreviewData data,
    String? name,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final object = context.findRenderObject();
    final box = object is RenderBox ? object : null;
    final origin = box != null && box.attached
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    void fail(String why) => messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('تعذّرت مشاركة الملف. $why')));
    try {
      await sharer.share(
        bytes: data.bytes,
        fileName: 'nutriflow-$planId.pdf',
        // The name is missing when the plan's record failed to load.
        text: name == null || name.trim().isEmpty
            ? 'الخطة الغذائية'
            : 'الخطة الغذائية — $name',
        origin: origin,
      );
    } on PdfShareFailure catch (e) {
      debugLog('pdf preview: share failed: $e');
      fail(e.message(l10n));
    } on Exception catch (e) {
      debugLog('pdf preview: share failed: ${e.runtimeType}');
      fail('أعد المحاولة.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preview = ref.watch(pdfPreviewProvider(planId));
    final detail = ref.watch(planDetailProvider(planId));
    final plan = detail.valueOrNull?.plan;
    void retry() => ref.invalidate(pdfPreviewProvider(planId));
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    // A failed rebuild still carries the pages it replaced; they no longer
    // match the saved design, so the failure is shown instead of them.
    final failed = preview.hasError && !preview.isLoading;
    final data = failed ? null : preview.valueOrNull;
    final updating = preview.isLoading && data != null;
    final design = _designs
        .where((d) => d.id == plan?.pdfLayout)
        .firstOrNull
        ?.labelAr;

    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverSafeArea(
                  bottom: false,
                  sliver: SliverToBoxAdapter(
                    child: InkTopBar(
                      actions: [
                        if (updating)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                              end: InkSpace.s3,
                            ),
                            child: Semantics(
                              liveRegion: true,
                              label: 'جارٍ تحديث المعاينة',
                              child: SizedBox.square(
                                dimension: InkSpace.iconSmall,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: c.ink,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverInkWidth(
                  sliver: SliverList.list(
                    children: [
                      Text(
                        'ملف الخطة',
                        style: t.captionStrong.copyWith(color: c.inkMuted),
                      ),
                      Semantics(
                        header: true,
                        child: Text(plan?.patientName ?? '…', style: t.title),
                      ),
                      // Without the plan's record there is no name and no
                      // design to change: said, with its own retry.
                      if (detail case AsyncError(
                        :final error,
                      ) when plan == null)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            top: InkSpace.s3,
                          ),
                          child: InkErrorInline(
                            title: 'تعذّر تحميل بيانات الخطة',
                            error: error,
                            onRetry: () =>
                                ref.invalidate(planDetailProvider(planId)),
                          ),
                        ),
                      if (data != null)
                        Text(
                          [
                            l10n.corePageCount(data.pages.length),
                            ?design,
                          ].join(' · '),
                          style: t.caption.copyWith(color: c.inkMuted),
                        ),
                      const SizedBox(height: InkSpace.s5),
                    ],
                  ),
                ),
                SliverInkWidth(
                  sliver: data != null
                      ? _Pages(data: data, updating: updating)
                      : SliverToBoxAdapter(
                          child: switch (preview) {
                            _ when preview.isLoading => const _Preparing(),
                            AsyncError(:final error)
                                when error
                                    is PdfServiceNotConfiguredException =>
                              const InkEmpty(
                                line:
                                    'إنشاء الملفات غير متاح في هذه النسخة. '
                                    'الخطة محفوظة، وتُعاين حين تُفعَّل الخدمة.',
                              ),
                            AsyncError(:final error)
                                when error is PdfExportFailure =>
                              Semantics(
                                liveRegion: true,
                                child: InkEmpty(
                                  line: error.message(l10n),
                                  actionLabel: error.canRetry
                                      ? 'إعادة المحاولة'
                                      : null,
                                  actionIcon: InkIcons.retry,
                                  onAction: error.canRetry ? retry : null,
                                ),
                              ),
                            AsyncError(:final error) => InkErrorInline(
                              title: 'تعذّر تجهيز الملف',
                              error: error,
                              onRetry: retry,
                            ),
                            _ => const _Preparing(),
                          },
                        ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: InkSpace.s8)),
              ],
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: c.canvas,
              border: Border(top: BorderSide(color: c.hairline)),
            ),
            child: SafeArea(
              top: false,
              child: InkWidth(
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    vertical: InkSpace.s3,
                  ),
                  child: Row(
                    children: [
                      InkButton.secondary(
                        label: 'التصميم',
                        icon: InkIcons.palette,
                        onPressed: plan == null
                            ? null
                            : () => _openStyle(context),
                      ),
                      const SizedBox(width: InkSpace.s3),
                      Expanded(
                        child: Builder(
                          builder: (context) => InkButton(
                            label: data == null && preview.isLoading
                                ? 'جارٍ التجهيز…'
                                : 'مشاركة الملف',
                            icon: InkIcons.share,
                            expand: true,
                            onPressed: data == null || updating
                                ? null
                                : () => _startShare(
                                    context,
                                    ref,
                                    data,
                                    plan?.patientName,
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The pages, built as they scroll into view: a long plan has dozens, and
/// each one decoded at once at raster size would exhaust a phone's memory.
/// Each page is decoded at the width it is shown, not at the 144-dpi
/// raster's.
class _Pages extends StatelessWidget {
  const _Pages({required this.data, required this.updating});

  final PdfPreviewData data;
  final bool updating;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    final count = data.pages.length;
    return SliverAnimatedOpacity(
      opacity: updating ? 0.5 : 1,
      duration: context.motionFor(context.motion.quick),
      sliver: SliverList.builder(
        itemCount: count,
        itemBuilder: (context, i) => Column(
          children: [
            Semantics(
              image: true,
              label: 'الصفحة ${i + 1} من $count',
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: InkSpace.cardRadius,
                  border: Border.all(color: c.hairline),
                ),
                child: ClipRRect(
                  borderRadius: InkSpace.cardRadius,
                  child: LayoutBuilder(
                    builder: (context, box) => Image.memory(
                      data.pages[i],
                      fit: BoxFit.fitWidth,
                      gaplessPlayback: true,
                      cacheWidth:
                          (box.maxWidth *
                                  MediaQuery.devicePixelRatioOf(context))
                              .ceil(),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                vertical: InkSpace.s3,
              ),
              child: ExcludeSemantics(
                child: Text(
                  '${i + 1} / $count',
                  textDirection: TextDirection.ltr,
                  style: t.numberSmall.copyWith(color: c.inkMuted),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// First build: an A4-shaped placeholder and why it may take a while.
class _Preparing extends StatelessWidget {
  const _Preparing();

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text('جارٍ تجهيز الملف…', style: t.bodyStrong),
        ),
        Text(
          'عادةً ثوانٍ قليلة، وقد يصل إلى دقيقة في أول ملف من اليوم.',
          style: t.caption.copyWith(color: c.inkMuted),
        ),
        const SizedBox(height: InkSpace.s4),
        const AspectRatio(
          aspectRatio: 210 / 297,
          child: Skeleton(radius: InkSpace.cardRadius),
        ),
      ],
    );
  }
}

/// Design, palette and watermark. Each change saves at once and rebuilds
/// the preview; the old pages stay visible meanwhile.
class _StyleSheet extends ConsumerWidget {
  const _StyleSheet({required this.planId});

  final String planId;

  /// Saves one change, then rebuilds the preview. The preview is taken
  /// before the save: the sheet may be closed by the time it lands, and
  /// the new design must still reach the pages on screen.
  void _apply(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function() save,
  ) {
    final preview = ref.read(pdfPreviewProvider(planId).notifier);
    unawaited(_saveThenRegenerate(context, preview, save));
  }

  /// runInk reports a failed save; a failed render becomes the preview's
  /// error state, with its own retry. Neither throws.
  static Future<void> _saveThenRegenerate(
    BuildContext context,
    PdfPreviewNotifier preview,
    Future<void> Function() save,
  ) async {
    final ok = await runInk(context, save, failure: 'تعذّر حفظ التصميم.');
    if (ok) preview.regenerate();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final plan = ref.watch(planDetailProvider(planId)).valueOrNull?.plan;
    if (plan == null) return const SizedBox.shrink();
    final n = ref.read(planDetailProvider(planId).notifier);
    final fresh = plan.pdfLayout == freshInkLayoutId;
    return InkSheetScaffold(
      title: 'تصميم الملف',
      primary: InkButton(
        label: 'تم',
        expand: true,
        onPressed: () => Navigator.of(context).pop(),
      ),
      children: [
        Text('التصميم', style: t.section),
        const SizedBox(height: InkSpace.s3),
        for (final d in _designs) ...[
          InkTile.card(
            tone: d.id == plan.pdfLayout
                ? InkTileTone.selected
                : InkTileTone.sunken,
            padding: const EdgeInsetsDirectional.all(InkSpace.s3),
            onTap: d.id == plan.pdfLayout
                ? null
                : () => _apply(context, ref, () => n.updatePdfLayout(d.id)),
            semanticLabel: [
              d.labelAr,
              d.descriptionAr,
              if (d.id == plan.pdfLayout) 'مختار',
            ].join('. '),
            child: ExcludeSemantics(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d.labelAr,
                          style: t.bodyStrong.copyWith(
                            color: d.id == plan.pdfLayout
                                ? c.onSelected
                                : c.ink,
                          ),
                        ),
                        Text(
                          d.descriptionAr,
                          style: t.caption.copyWith(
                            color: d.id == plan.pdfLayout
                                ? c.onSelected.withValues(alpha: 0.75)
                                : c.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (d.id == plan.pdfLayout)
                    InkIcon(InkIcons.check, color: c.onSelected),
                ],
              ),
            ),
          ),
          const SizedBox(height: InkSpace.s2),
        ],
        const SizedBox(height: InkSpace.s4),
        Text('الألوان', style: t.section),
        const SizedBox(height: InkSpace.s2),
        if (fresh)
          Text(
            'لتصميم «حبر طازج» ألوانه الثابتة: الأخضر الداكن وألوان الماكروز.',
            style: t.body.copyWith(color: c.inkMuted),
          )
        else ...[
          Wrap(
            spacing: InkSpace.s3,
            runSpacing: InkSpace.s3,
            children: [
              for (final p in _palettes)
                Semantics(
                  button: true,
                  selected: p.id == plan.theme,
                  label: p.label(l10n),
                  excludeSemantics: true,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: p.id == plan.theme
                        ? null
                        : () => _apply(context, ref, () => n.updateTheme(p.id)),
                    child: Column(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: p.primary,
                            border: Border.all(
                              color: p.id == plan.theme ? c.ink : c.hairline,
                              width: p.id == plan.theme ? 3 : 1,
                            ),
                          ),
                          child: p.id == plan.theme
                              ? Center(
                                  child: InkIcon(
                                    InkIcons.check,
                                    color: c.onBrand,
                                  ),
                                )
                              : null,
                        ),
                        const SizedBox(height: InkSpace.s1),
                        Text(
                          p.label(l10n),
                          style: (p.id == plan.theme
                              ? t.captionStrong
                              : t.caption),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          if (!_palettes.any((p) => p.id == plan.theme))
            Padding(
              padding: const EdgeInsetsDirectional.only(top: InkSpace.s2),
              child: Text(
                'اللون الحالي: ${PdfThemes.byId(plan.theme).label(l10n)}',
                style: t.caption.copyWith(color: c.inkMuted),
              ),
            ),
        ],
        const SizedBox(height: InkSpace.s4),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: plan.logoWatermark,
          onChanged: (v) =>
              _apply(context, ref, () => n.updateLogoWatermark(v)),
          title: Text('الشعار كعلامة مائية', style: t.bodyStrong),
          subtitle: Text(
            'يظهر خفيفًا خلف محتوى الصفحات، ويبقى على الغلاف في الحالتين.',
            style: t.caption.copyWith(color: c.inkMuted),
          ),
        ),
      ],
    );
  }
}
