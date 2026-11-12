import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/plan.dart';
import '../../providers/plan_providers.dart';
import '../../services/pdf_export_service.dart';
import '../../theme/breakpoints.dart';
import '../../theme/pdf_themes.dart';
import '../../theme/tokens.dart';
import '../../ui/buttons.dart';
import '../../ui/content_width.dart';
import '../../ui/dialogs.dart';
import '../../ui/fields.dart';
import '../../ui/form_surfaces.dart';
import '../../ui/page.dart';
import '../../ui/panel.dart';
import '../../ui/states.dart';
import '../../ui/ui_strings.dart';
import '../../widgets/pdf_layout_picker.dart';
import '../../widgets/pdf_theme_picker.dart';
import 'plan_days_tab.dart';
import 'plan_extras_tabs.dart';

/// One plan: the patient's name and its facts, then the plan's five
/// sections as tabs, in the order the dietitian works through them.
///
/// Page pattern: Detail / Record. Actions in the header: export (primary),
/// and the PDF's look and deleting the plan in the ⋯ menu.
///
/// Motion: tab changes follow the theme's medium duration and collapse to
/// an instant switch under reduced motion. No haptics: the app has no
/// setting to turn them off, so every slot is a declared silence.
class PlanDetailScreen extends ConsumerStatefulWidget {
  const PlanDetailScreen({super.key, required this.planId});

  final String planId;

  @override
  ConsumerState<PlanDetailScreen> createState() => _PlanDetailScreenState();
}

/// The plan's sections. Allowed and forbidden share one tab with a toggle.
/// Labels are one short word each so all five fit on a 360 px phone.
enum _PlanTab {
  days('الأيام'),
  drinks('المشروبات'),
  supplements('المكملات'),
  foodLists('الأطعمة'),
  closing('الختام');

  const _PlanTab(this.label);
  final String label;
}

class _PlanDetailScreenState extends ConsumerState<PlanDetailScreen>
    with SingleTickerProviderStateMixin {
  TabController? _tabs;
  bool _exporting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tabs ??= TabController(
      length: _PlanTab.values.length,
      vsync: this,
      animationDuration: resolveMotion(context, context.motion.medium),
    );
  }

  @override
  void dispose() {
    _tabs?.dispose();
    super.dispose();
  }

  Future<void> _export(Plan plan) async {
    // Captured before the awaits: the screen may be gone when they return.
    final box = context.findRenderObject() as RenderBox?;
    setState(() => _exporting = true);
    try {
      final bytes = await PdfExportService().generatePlanPdf(widget.planId);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/nutriflow-plan-${widget.planId}.pdf');
      await file.writeAsBytes(bytes);
      if (!mounted) return;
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
    } on PdfServiceNotConfiguredException {
      if (mounted) {
        showFeedback(
          context,
          'إنشاء ملفات PDF غير متاح في هذه النسخة من التطبيق. الخطة محفوظة ويمكن تصديرها لاحقًا.',
          kind: FeedbackKind.error,
        );
      }
    } catch (e) {
      if (mounted) {
        showFeedback(
          context,
          'تعذّر تجهيز ملف الخطة. ${friendlyMessage(e)}',
          kind: FeedbackKind.error,
          onRetry: () => _export(plan),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _editStyle(Plan plan) async {
    final saved = await showEditorSheet<bool>(
      context,
      builder: (_) => _PdfStyleSheet(planId: widget.planId, plan: plan),
    );
    if (saved == true && mounted) showFeedback(context, 'حُفظ مظهر الملف.');
  }

  Future<void> _delete(Plan plan) async {
    final confirmed = await confirmDestructive(
      context,
      title: 'حذف خطة «${plan.patientName}»؟',
      body:
          'تُحذف أيامها ووجباتها ومكملاتها معها. لا يمكن التراجع عن هذا الإجراء.',
      confirmLabel: 'حذف الخطة',
    );
    if (!confirmed || !mounted) return;
    final navigator = Navigator.of(context);
    final ok = await runWithFeedback(
      context,
      () => ref.read(planListProvider.notifier).delete(widget.planId),
      failure: UiStrings.deleteFailed,
    );
    if (ok && navigator.mounted) {
      navigator.pop();
      if (navigator.context.mounted) {
        showFeedback(navigator.context, 'حُذفت خطة ${plan.patientName}.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(planDetailProvider(widget.planId));
    return detail.when(
      skipLoadingOnRefresh: true,
      loading: () => const _PlanLoading(),
      error: (e, _) => _PlanError(
        error: e,
        onRetry: () => ref.invalidate(planDetailProvider(widget.planId)),
      ),
      data: (state) => _PlanView(
        state: state,
        tabs: _tabs!,
        exporting: _exporting,
        meta: _metaLine(state),
        onExport: () => _export(state.plan),
        onEditStyle: () => _editStyle(state.plan),
        onDelete: () => _delete(state.plan),
      ),
    );
  }

  String _metaLine(PlanDetailState state) {
    final p = state.plan;
    final days = switch (p.durationDays) {
      1 => 'يوم واحد',
      2 => 'يومان',
      >= 3 && <= 10 => '${p.durationDays} أيام',
      _ => '${p.durationDays} يومًا',
    };
    final created = p.createdAt;
    return [
      days,
      if (p.fastingHours != null) 'صيام ${p.fastingHours} ساعة',
      if (created != null)
        'أُنشئت ${created.day} ${_months[created.month - 1]}',
    ].join(' · ');
  }
}

/// The loaded plan: header, section tabs, and on phones the export bar.
class _PlanView extends StatelessWidget {
  const _PlanView({
    required this.state,
    required this.tabs,
    required this.exporting,
    required this.meta,
    required this.onExport,
    required this.onEditStyle,
    required this.onDelete,
  });

  final PlanDetailState state;
  final TabController tabs;
  final bool exporting;
  final String meta;
  final VoidCallback onExport;
  final VoidCallback onEditStyle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    // On a phone the export action is a full-width bar at the bottom, in
    // thumb reach, and the header keeps its width for the patient's name.
    final compact = context.isCompact;
    final export = AppButton(
      label: exporting ? 'جارٍ التجهيز…' : 'تصدير PDF',
      icon: Icons.ios_share,
      busy: exporting,
      expand: compact,
      onPressed: onExport,
    );
    // Its own messenger, so feedback floats above the export bar instead of
    // covering it.
    return ScaffoldMessenger(
      child: Scaffold(
        backgroundColor: context.palette.canvas,
        bottomNavigationBar: compact
            ? StickyFooter(size: ContentSize.content, primary: export)
            : null,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              ContentWidth(
                child: PageHeader(
                  title: state.plan.patientName,
                  subtitle: meta,
                  actions: [
                    if (!compact) export,
                    RowMenu(
                      tooltip: 'خيارات الخطة',
                      items: [
                        RowMenuItem(
                          label: 'مظهر ملف PDF',
                          icon: Icons.palette_outlined,
                          onSelected: onEditStyle,
                        ),
                        RowMenuItem(
                          label: 'حذف الخطة',
                          icon: Icons.delete_outline,
                          destructive: true,
                          onSelected: onDelete,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              _PlanTabBar(controller: tabs),
              Expanded(
                child: TabBarView(
                  controller: tabs,
                  children: [
                    PlanDaysTab(planId: state.plan.id, days: state.days),
                    PlanDrinksTab(planId: state.plan.id),
                    PlanSupplementsTab(planId: state.plan.id),
                    PlanFoodListsTab(planId: state.plan.id),
                    PlanClosingTab(planId: state.plan.id),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _months = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

/// The section tabs, full width under the header, scrolling sideways when
/// labels do not fit (they never wrap).
class _PlanTabBar extends StatelessWidget {
  const _PlanTabBar({required this.controller});

  final TabController controller;

  @override
  Widget build(BuildContext context) {
    // Phones: five equal tabs, all visible. Wider: tabs sized to labels.
    final compact = context.isCompact;
    return ContentWidth(
      child: TabBar(
        controller: controller,
        isScrollable: !compact,
        tabAlignment: compact ? TabAlignment.fill : TabAlignment.start,
        labelPadding: compact ? EdgeInsets.zero : null,
        labelStyle: compact ? context.text.labelMedium : null,
        unselectedLabelStyle: compact ? context.text.labelMedium : null,
        tabs: [for (final t in _PlanTab.values) Tab(text: t.label)],
      ),
    );
  }
}

/// Loading: the header and the day's panel as placeholders, after a short
/// delay so a fast load never flashes them.
class _PlanLoading extends StatelessWidget {
  const _PlanLoading();

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return Scaffold(
      backgroundColor: context.palette.canvas,
      body: SafeArea(
        child: DelayedReveal(
          child: ContentWidth(
            top: m.s4,
            // Shaped like the loaded page — title, metadata, tabs, the day
            // stepper and the slots — so nothing jumps when data arrives.
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SkeletonBar(widthFactor: 0.4, height: m.s6),
                SizedBox(height: m.s2),
                SkeletonBar(widthFactor: 0.6, height: m.s3),
                SizedBox(height: m.s8),
                SkeletonBar(height: m.s8),
                SizedBox(height: m.s4),
                SkeletonBar(height: m.controlHeight + m.s2),
                SizedBox(height: m.s6),
                SkeletonBar(height: m.rowMinHeight),
                SizedBox(height: m.s6),
                const Panel(
                  children: [SkeletonRows(count: 5, withLeading: false)],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The plan could not load: the page keeps its back button and frame, and
/// says what to do.
class _PlanError extends StatelessWidget {
  const _PlanError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppPage(
      header: const PageHeader(title: 'الخطة'),
      slivers: [
        SliverPanelBox(
          child: ErrorMessage(
            title: 'تعذّر فتح الخطة',
            error: error,
            onRetry: onRetry,
          ),
        ),
      ],
    );
  }
}

/// Layout, palette and logo watermark for this plan's PDF.
class _PdfStyleSheet extends ConsumerStatefulWidget {
  const _PdfStyleSheet({required this.planId, required this.plan});

  final String planId;
  final Plan plan;

  @override
  ConsumerState<_PdfStyleSheet> createState() => _PdfStyleSheetState();
}

class _PdfStyleSheetState extends ConsumerState<_PdfStyleSheet> {
  late String _layout = widget.plan.pdfLayout;
  late String _theme = widget.plan.theme;
  late bool _watermark = widget.plan.logoWatermark;
  final _form = AppFormController();

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  Future<Object?> _save() async {
    final notifier = ref.read(planDetailProvider(widget.planId).notifier);
    final ok = await runWithFeedback(context, () async {
      if (_layout != widget.plan.pdfLayout) {
        await notifier.updatePdfLayout(_layout);
      }
      if (_theme != widget.plan.theme) await notifier.updateTheme(_theme);
      if (_watermark != widget.plan.logoWatermark) {
        await notifier.updateLogoWatermark(_watermark);
      }
    });
    return ok ? true : null;
  }

  @override
  Widget build(BuildContext context) {
    final form = _form;
    return EditorSheet(
      title: 'مظهر ملف PDF',
      submitLabel: 'حفظ المظهر',
      controller: form,
      onSubmit: _save,
      children: [
        PdfLayoutPicker(
          selected: _layout,
          theme: PdfThemes.byId(_theme),
          onChanged: (id) {
            form.markDirty();
            setState(() => _layout = id);
          },
        ),
        PdfThemePicker(
          selected: _theme,
          onChanged: (id) {
            form.markDirty();
            setState(() => _theme = id);
          },
        ),
        Panel(
          children: [
            SwitchRow(
              label: 'الشعار كعلامة مائية',
              subtitle:
                  'يظهر الشعار خفيفًا خلف محتوى الصفحات. يبقى على صفحة الغلاف في الحالتين.',
              value: _watermark,
              onChanged: (v) {
                form.markDirty();
                setState(() => _watermark = v);
              },
            ),
          ],
        ),
      ],
    );
  }
}
