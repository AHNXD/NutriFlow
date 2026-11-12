import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/plan.dart';
import '../../providers/pdf_preview_providers.dart';
import '../../providers/plan_providers.dart';
import '../../services/pdf_export_service.dart';
import '../../theme/breakpoints.dart';
import '../../theme/pdf_themes.dart';
import '../../theme/tokens.dart';
import '../../ui/buttons.dart';
import '../../ui/content_width.dart';
import '../../ui/dialogs.dart';
import '../../ui/form_surfaces.dart';
import '../../ui/layout.dart';
import '../../ui/page.dart';
import '../../ui/panel.dart';
import '../../ui/states.dart';
import '../../widgets/pdf_layout_picker.dart';
import '../../widgets/pdf_theme_picker.dart';

/// The plan's PDF exactly as the patient will get it, before it is sent.
///
/// Phone: the pages stacked, with Share and the style sheet in a bottom bar.
/// Tablet: the pages beside a fixed style panel, Share in the header. Style
/// changes apply at once and the pages are rebuilt; the old pages stay on
/// screen until the new ones are ready.
class PdfPreviewScreen extends ConsumerWidget {
  const PdfPreviewScreen({super.key, required this.planId});

  final String planId;

  Future<void> _share(BuildContext context, WidgetRef ref, Plan plan) async {
    final data = ref.read(pdfPreviewProvider(planId)).valueOrNull;
    if (data == null) return;
    final box = context.findRenderObject() as RenderBox?;
    await runWithFeedback(context, () async {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/nutriflow-plan-$planId.pdf');
      await file.writeAsBytes(data.bytes);
      // iPad and macOS show the share sheet as a popover anchored here.
      final origin = box != null && box.attached
          ? box.localToGlobal(Offset.zero) & box.size
          : null;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'خطة غذائية — NutriFlow',
          sharePositionOrigin: origin,
        ),
      );
    }, failure: 'تعذّرت مشاركة الملف.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(
      planDetailProvider(planId).select((s) => s.valueOrNull?.plan),
    );
    final preview = ref.watch(pdfPreviewProvider(planId));
    final compact = context.isCompact;
    final wide = context.windowSize.canShowTwoPanes;
    final ready = preview.hasValue && !preview.isLoading;

    final share = AppButton(
      label: ready ? 'مشاركة الملف' : 'جارٍ التجهيز…',
      icon: Icons.ios_share,
      busy: !ready && !preview.hasError,
      expand: compact,
      onPressed: plan == null || !ready
          ? null
          : () => _share(context, ref, plan),
    );

    final pages = _Pages(planId: planId, value: preview);

    return ScaffoldMessenger(
      child: Scaffold(
        backgroundColor: context.palette.canvas,
        bottomNavigationBar: wide
            ? null
            : StickyFooter(
                size: ContentSize.content,
                primary: share,
                secondary: plan == null
                    ? null
                    : AppButton.secondary(
                        label: 'المظهر',
                        icon: Icons.palette_outlined,
                        onPressed: () => showModalBottomSheet<void>(
                          context: context,
                          useRootNavigator: true,
                          isScrollControlled: true,
                          useSafeArea: true,
                          showDragHandle: false,
                          constraints: BoxConstraints(
                            maxHeight: MediaQuery.sizeOf(context).height * 0.9,
                          ),
                          builder: (_) => _StyleSheet(planId: planId),
                        ),
                      ),
              ),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              ContentWidth(
                child: PageHeader(
                  title: 'معاينة الملف',
                  subtitle: plan?.patientName,
                  actions: [if (wide) share],
                ),
              ),
              Expanded(
                child: wide && plan != null
                    ? TwoPane(
                        start: pages,
                        endWidth: context.metrics.sidePanelWidth,
                        end: _StylePanel(planId: planId),
                      )
                    : pages,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The pages, or what is happening instead.
class _Pages extends ConsumerWidget {
  const _Pages({required this.planId, required this.value});

  final String planId;
  final AsyncValue<PdfPreviewData> value;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final m = context.metrics;
    final data = value.valueOrNull;

    if (data == null) {
      final error = value.error;
      final Widget message = switch (error) {
        null => const _Preparing(),
        PdfServiceNotConfiguredException() => const StateMessage(
          icon: Icons.cloud_off_outlined,
          title: 'إنشاء ملفات PDF غير متاح',
          body:
              'هذه النسخة من التطبيق غير متصلة بخدمة إنشاء الملفات. الخطة محفوظة، ويمكن معاينتها ومشاركتها عند تفعيل الخدمة.',
        ),
        _ => ErrorMessage(
          title: 'تعذّر تجهيز ملف الخطة',
          error: error,
          onRetry: () => ref.invalidate(pdfPreviewProvider(planId)),
        ),
      };
      return SingleChildScrollView(
        child: ContentWidth(
          size: ContentSize.form,
          top: m.s4,
          child: Panel(children: [message]),
        ),
      );
    }

    return ColoredBox(
      color: p.sunken,
      child: Column(
        children: [
          // A rebuild after a style change keeps the pages and shows this.
          if (value.isLoading) const _Updating(),
          Expanded(
            child: ListView.separated(
              padding: EdgeInsetsDirectional.symmetric(vertical: m.s6),
              itemCount: data.pages.length,
              separatorBuilder: (_, _) => SizedBox(height: m.s6),
              itemBuilder: (context, i) => ContentWidth(
                size: ContentSize.form,
                child: Semantics(
                  image: true,
                  label: 'الصفحة ${i + 1} من ${data.pages.length}',
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: p.hairline,
                        width: m.hairlineWidth,
                      ),
                      boxShadow: p.shadowFloat,
                    ),
                    child: Image.memory(
                      data.pages[i],
                      fit: BoxFit.fitWidth,
                      gaplessPlayback: true,
                    ),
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

/// First build of the file. Says why it may take a while, since the PDF
/// service can need up to a minute to wake up.
class _Preparing extends StatelessWidget {
  const _Preparing();

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: EdgeInsetsDirectional.symmetric(
          horizontal: m.s6,
          vertical: m.s8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'جارٍ تجهيز ملف الخطة…',
              style: context.text.titleMedium,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: m.s1),
            Text(
              'يستغرق ذلك عادة ثوانيَ قليلة، وقد يصل إلى دقيقة في أول ملف من اليوم.',
              textAlign: TextAlign.center,
              style: context.text.bodyMedium?.copyWith(
                color: context.palette.inkMuted,
              ),
            ),
            if (!still) ...[
              SizedBox(height: m.s4),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: m.emptyStateMaxWidth / 2),
                child: const LinearProgressIndicator(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Updating extends StatelessWidget {
  const _Updating();

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      liveRegion: true,
      label: 'جارٍ تحديث المعاينة',
      child: still
          ? Padding(
              padding: EdgeInsetsDirectional.only(top: context.metrics.s2),
              child: Text(
                'جارٍ تحديث المعاينة…',
                style: context.text.bodyMedium,
              ),
            )
          : const LinearProgressIndicator(),
    );
  }
}

/// Layout, palette and watermark. Each change saves at once and rebuilds
/// the preview.
class PdfStyleControls extends ConsumerWidget {
  const PdfStyleControls({super.key, required this.planId});

  final String planId;

  Future<void> _apply(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function(PlanDetailNotifier n) change,
  ) async {
    final notifier = ref.read(planDetailProvider(planId).notifier);
    final ok = await runWithFeedback(context, () => change(notifier));
    if (ok) ref.read(pdfPreviewProvider(planId).notifier).regenerate();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(
      planDetailProvider(planId).select((s) => s.valueOrNull?.plan),
    );
    if (plan == null) return const SizedBox.shrink();
    final m = context.metrics;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: m.s6,
      children: [
        PdfLayoutPicker(
          selected: plan.pdfLayout,
          theme: PdfThemes.byId(plan.theme),
          onChanged: (id) => _apply(context, ref, (n) => n.updatePdfLayout(id)),
        ),
        PdfThemePicker(
          selected: plan.theme,
          onChanged: (id) => _apply(context, ref, (n) => n.updateTheme(id)),
        ),
        Panel(
          children: [
            SwitchRow(
              label: 'الشعار كعلامة مائية',
              subtitle:
                  'يظهر الشعار خفيفًا خلف محتوى الصفحات، ويبقى على صفحة الغلاف في الحالتين.',
              value: plan.logoWatermark,
              onChanged: (v) =>
                  _apply(context, ref, (n) => n.updateLogoWatermark(v)),
            ),
          ],
        ),
      ],
    );
  }
}

/// The style controls as a fixed panel beside the pages (tablet).
class _StylePanel extends StatelessWidget {
  const _StylePanel({required this.planId});

  final String planId;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return ColoredBox(
      color: context.palette.surface,
      child: SingleChildScrollView(
        padding: EdgeInsetsDirectional.all(m.s6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: m.s4,
          children: [
            Semantics(
              header: true,
              child: Text('مظهر الملف', style: context.text.titleLarge),
            ),
            PdfStyleControls(planId: planId),
          ],
        ),
      ),
    );
  }
}

/// The style controls as a sheet over the pages (phone).
class _StyleSheet extends StatelessWidget {
  const _StyleSheet({required this.planId});

  final String planId;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetHeader(title: 'مظهر الملف'),
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsetsDirectional.fromSTEB(m.s6, 0, m.s6, m.s6),
            child: PdfStyleControls(planId: planId),
          ),
        ),
      ],
    );
  }
}
