import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/plan.dart';
import '../../providers/plan_providers.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../ui/buttons.dart';
import '../../ui/content_width.dart';
import '../../ui/dialogs.dart';
import '../../ui/page.dart';
import '../../ui/panel.dart';
import '../../ui/states.dart';
import '../../ui/ui_strings.dart';
import 'pdf_preview_screen.dart';
import 'plan_days_tab.dart';
import 'plan_extras_tabs.dart';

/// One plan: the patient's name and its facts, then the plan's five
/// sections as tabs, in the order the dietitian works through them.
///
/// Page pattern: Detail / Record. Actions in the header: preview the PDF
/// (primary; the PDF's look and sharing live on the preview), and deleting
/// the plan in the ⋯ menu.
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

  void _preview() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PdfPreviewScreen(planId: widget.planId),
    ),
  );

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
        meta: _metaLine(state),
        onPreview: _preview,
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
    required this.meta,
    required this.onPreview,
    required this.onDelete,
  });

  final PlanDetailState state;
  final TabController tabs;
  final String meta;
  final VoidCallback onPreview;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    // On a phone the preview action is a full-width bar at the bottom, in
    // thumb reach, and the header keeps its width for the patient's name.
    final compact = context.isCompact;
    final export = AppButton(
      label: 'معاينة PDF',
      icon: Icons.picture_as_pdf_outlined,
      expand: compact,
      onPressed: onPreview,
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
