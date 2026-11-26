import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_export_sheet.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_layout.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_preview_providers.dart';
import 'package:nutri_flow/l10n/app_failures.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/services/pdf_export_service.dart';
import 'package:nutri_flow/services/pdf_share_service.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/states.dart';

/// Pattern: Detail / Record. The plan's PDF exactly as it will be sent,
/// page by page, with Share as the primary action at the bottom. Design
/// reopens the export sheet; its Generate builds the file again.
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

  /// The preview is taken before the sheet opens: the new design must
  /// reach the pages on screen. Closing the sheet changes nothing.
  void _openDesign(BuildContext context, WidgetRef ref) {
    final preview = ref.read(pdfPreviewProvider(planId).notifier);
    launchInk(context, () async {
      final generate = await showPdfExportSheet(context, planId: planId);
      if (generate) preview.regenerate();
      return null;
    });
  }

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
      ..showSnackBar(SnackBar(content: Text(l10n.pdfShareFailed(why))));
    try {
      await sharer.share(
        bytes: data.bytes,
        fileName: 'nutriflow-$planId.pdf',
        // The name is missing when the plan's record failed to load.
        text: name == null || name.trim().isEmpty
            ? l10n.pdfShareText
            : l10n.pdfShareTextNamed(name),
        origin: origin,
      );
    } on PdfShareFailure catch (e) {
      debugLog('pdf preview: share failed: $e');
      fail(e.message(l10n));
    } on Exception catch (e) {
      debugLog('pdf preview: share failed: ${e.runtimeType}');
      fail(l10n.pdfTryAgain);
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
    final design = PdfLayouts.all
        .where((d) => d.id == plan?.pdfLayout)
        .firstOrNull
        ?.label(l10n);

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
                              label: l10n.pdfUpdating,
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
                        l10n.pdfEyebrow,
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
                            title: l10n.pdfPlanLoadFailed,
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
                              InkEmpty(line: l10n.pdfNotConfigured),
                            AsyncError(:final error)
                                when error is PdfExportFailure =>
                              Semantics(
                                liveRegion: true,
                                child: InkEmpty(
                                  line: error.message(l10n),
                                  actionLabel: error.canRetry
                                      ? l10n.actionRetry
                                      : null,
                                  actionIcon: InkIcons.retry,
                                  onAction: error.canRetry ? retry : null,
                                ),
                              ),
                            AsyncError(:final error) => InkErrorInline(
                              title: l10n.pdfPrepareFailed,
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
                        label: l10n.pdfDesign,
                        icon: InkIcons.palette,
                        onPressed: plan == null
                            ? null
                            : () => _openDesign(context, ref),
                      ),
                      const SizedBox(width: InkSpace.s3),
                      Expanded(
                        child: Builder(
                          builder: (context) => InkButton(
                            label: data == null && preview.isLoading
                                ? l10n.pdfPreparing
                                : l10n.pdfShare,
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
    final l10n = AppLocalizations.of(context);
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
              label: l10n.pdfPageSemantic(i + 1, count),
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
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(l10n.pdfPreparingFile, style: t.bodyStrong),
        ),
        Text(
          l10n.pdfPreparingHint,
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
