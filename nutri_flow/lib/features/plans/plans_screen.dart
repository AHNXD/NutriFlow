import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_timing.dart';
import 'package:nutri_flow/core/text/fold.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/routing/routes.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/charts/bars.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/figures.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/ink_open.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// Pattern: List / Index. Plans by where they stand: running now (large,
/// with their progress and a direct PDF action), then the rest as compact
/// rows. Newest first within each.
class PlansScreen extends ConsumerStatefulWidget {
  const PlansScreen({super.key});

  @override
  ConsumerState<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends ConsumerState<PlansScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _delete(Plan plan) async {
    final ok = await confirmInk(
      context,
      title: 'حذف خطة ${plan.patientName}؟',
      body: 'تُحذف أيامها ووجباتها ومكملاتها معها. لا يمكن التراجع عن هذا.',
      confirmLabel: 'حذف الخطة',
    );
    if (!ok || !mounted) return;
    await runInk(
      context,
      () => ref.read(planListProvider.notifier).delete(plan.id),
      success: 'حُذفت خطة ${plan.patientName}.',
      failure: 'تعذّر الحذف.',
    );
  }

  void _menu(Plan plan) => unawaited(
    showInkSheet<void>(
      context,
      builder: (sheet) => InkSheetScaffold(
        title: plan.patientName,
        children: [
          InkGroup(
            children: [
              InkRow(
                leading: const InkIcon(InkIcons.plans),
                title: 'فتح الخطة',
                onTap: () {
                  Navigator.of(sheet).pop();
                  unawaited(openPlan(context, plan.id));
                },
              ),
              InkRow(
                leading: const InkIcon(InkIcons.file),
                title: 'معاينة PDF ومشاركته',
                onTap: () {
                  Navigator.of(sheet).pop();
                  unawaited(openPdf(context, plan.id));
                },
              ),
              InkRow(
                leading: InkIcon(InkIcons.trash, color: context.ink.dangerText),
                title: 'حذف الخطة',
                titleStyle: context.type.bodyStrong.copyWith(
                  color: context.ink.dangerText,
                ),
                onTap: () {
                  Navigator.of(sheet).pop();
                  // runInk reports a failed delete; nothing here throws.
                  unawaited(_delete(plan));
                },
              ),
            ],
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final plans = ref.watch(planListProvider);
    // A failed refresh keeps the loaded list (the error carries it), so the
    // failure is shown above the list rather than lost behind it.
    final refreshError = plans.hasValue && !plans.isLoading
        ? plans.error
        : null;
    final all = plans.valueOrNull ?? const <Plan>[];
    final hits = [
      for (final p in all)
        if (Fold.matches(p.patientName, _search.text)) p,
    ];
    final running = [
      for (final p in hits)
        if (PlanTiming.of(p).isRunning) p,
    ];
    final rest = [
      for (final p in hits)
        if (!PlanTiming.of(p).isRunning) p,
    ];
    final t = context.type;
    final c = context.ink;

    return InkRootPage(
      title: 'الخطط',
      eyebrow: plans.hasValue ? Format.plans(all.length) : null,
      onRefresh: () => ref.read(planListProvider.notifier).refresh(),
      slivers: [
        SliverInkWidth(
          sliver: SliverToBoxAdapter(
            child: InkSearchField(
              controller: _search,
              hint: 'ابحث باسم المريض',
              onChanged: (_) => setState(() {}),
            ),
          ),
        ),
        if (refreshError != null)
          SliverInkWidth(
            sliver: SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(top: InkSpace.s4),
                child: InkErrorInline(
                  title: 'تعذّر تحديث الخطط',
                  error: refreshError,
                  onRetry: () => ref.invalidate(planListProvider),
                ),
              ),
            ),
          ),
        SliverInkWidth(
          sliver: switch (plans) {
            AsyncError(:final error) when !plans.hasValue => SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(top: InkSpace.s5),
                child: InkErrorInline(
                  title: 'تعذّر تحميل الخطط',
                  error: error,
                  onRetry: () => ref.invalidate(planListProvider),
                ),
              ),
            ),
            _ when !plans.hasValue => const SliverToBoxAdapter(
              child: DelayedReveal(
                child: Padding(
                  padding: EdgeInsetsDirectional.only(top: InkSpace.s5),
                  child: Column(
                    children: [
                      Skeleton(height: 132, radius: InkSpace.tileRadius),
                      SizedBox(height: InkSpace.s3),
                      Skeleton(height: 132, radius: InkSpace.tileRadius),
                    ],
                  ),
                ),
              ),
            ),
            _ when all.isEmpty => SliverToBoxAdapter(
              child: InkEmpty(
                line: 'لا خطط بعد.',
                actionLabel: 'أنشئ أول خطة',
                onAction: () =>
                    unawaited(openNewPlan(context, newPatient: true)),
              ),
            ),
            _ when hits.isEmpty => SliverToBoxAdapter(
              child: InkEmpty(
                line: 'لا نتائج لـ «${_search.text.trim()}».',
                actionLabel: 'مسح البحث',
                actionIcon: InkIcons.close,
                onAction: () => setState(_search.clear),
              ),
            ),
            _ => SliverList.list(
              children: [
                if (running.isNotEmpty) ...[
                  InkSectionHeader(
                    'جارية الآن',
                    top: InkSpace.s6,
                    trailing: Text(
                      '${running.length}',
                      style: t.number.copyWith(color: c.inkMuted),
                    ),
                  ),
                  for (final p in running) ...[
                    _RunningCard(plan: p, onMenu: () => _menu(p)),
                    const SizedBox(height: InkSpace.s3),
                  ],
                ],
                if (rest.isNotEmpty) ...[
                  const InkSectionHeader('غير جارية', top: InkSpace.s6),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: InkSpace.cardRadius,
                    ),
                    child: Column(
                      children: [
                        for (final (i, p) in rest.indexed) ...[
                          if (i > 0)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                start: 72,
                              ),
                              child: Divider(color: c.hairline),
                            ),
                          _PlanRow(plan: p, onMenu: () => _menu(p)),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          },
        ),
      ],
    );
  }
}

class _RunningCard extends StatelessWidget {
  const _RunningCard({required this.plan, required this.onMenu});

  final Plan plan;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final timing = PlanTiming.of(plan);
    return InkOpen(
      radius: InkSpace.tileRadius,
      closed: (context, open) => InkTile(
        onTap: open,
        padding: const EdgeInsetsDirectional.fromSTEB(
          InkSpace.s5,
          InkSpace.s4,
          InkSpace.s2,
          InkSpace.s4,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Semantics(
                label:
                    'خطة ${plan.patientName}، '
                    'يوم ${timing.dayIndex} من ${timing.total}. فتح',
                excludeSemantics: true,
                button: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(plan.patientName, style: t.section),
                    const SizedBox(height: InkSpace.s3),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          'يوم',
                          style: t.caption.copyWith(color: c.inkMuted),
                        ),
                        const SizedBox(width: InkSpace.s1),
                        Text('${timing.dayIndex}', style: t.title),
                        const SizedBox(width: InkSpace.s1),
                        Text(
                          'من ${timing.total}',
                          style: t.caption.copyWith(color: c.inkMuted),
                        ),
                        if (plan.fastingHours != null) ...[
                          const SizedBox(width: InkSpace.s3),
                          Flexible(
                            child: Text(
                              '· صيام ${plan.fastingHours} ساعة',
                              style: t.caption.copyWith(color: c.inkMuted),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: InkSpace.s2),
                    MeterBar(
                      value: (timing.dayIndex ?? 0).toDouble(),
                      target: timing.total.toDouble(),
                      color: c.progress,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: InkSpace.s2),
            Column(
              children: [
                InkIconButton(
                  icon: InkIcons.file,
                  tooltip: 'PDF خطة ${plan.patientName}',
                  filled: true,
                  onPressed: () => unawaited(openPdf(context, plan.id)),
                ),
                InkIconButton(
                  icon: InkIcons.more,
                  tooltip: 'خيارات خطة ${plan.patientName}',
                  onPressed: onMenu,
                ),
              ],
            ),
          ],
        ),
      ),
      open: (_) => planBuilderFor(plan.id),
    );
  }
}

class _PlanRow extends StatelessWidget {
  const _PlanRow({required this.plan, required this.onMenu});

  final Plan plan;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    final timing = PlanTiming.of(plan);
    final meta = [
      Format.days(plan.durationDays),
      if (plan.fastingHours != null) 'صيام ${plan.fastingHours} ساعة',
      if (plan.createdAt != null) Format.dayMonth(plan.createdAt!),
    ].join(' · ');
    return InkOpen(
      closed: (context, open) => Semantics(
        button: true,
        label:
            '${plan.patientName}. $meta. ${timing.isFinished ? 'انتهت' : ''}',
        child: InkWell(
          onTap: open,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              InkSpace.s4,
              InkSpace.s3,
              InkSpace.s1,
              InkSpace.s3,
            ),
            child: Row(
              children: [
                InkAvatar(name: plan.patientName),
                const SizedBox(width: InkSpace.s3),
                Expanded(
                  child: ExcludeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(plan.patientName, style: t.bodyStrong),
                        Text(
                          meta,
                          style: t.caption.copyWith(color: c.inkMuted),
                        ),
                        if (timing.isFinished)
                          Text(
                            'انتهت',
                            style: t.captionStrong.copyWith(color: c.inkMuted),
                          ),
                      ],
                    ),
                  ),
                ),
                InkIconButton(
                  icon: InkIcons.more,
                  tooltip: 'خيارات خطة ${plan.patientName}',
                  onPressed: onMenu,
                ),
              ],
            ),
          ),
        ),
      ),
      open: (_) => planBuilderFor(plan.id),
    );
  }
}
