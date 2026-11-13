import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/plan.dart';
import '../../../providers/dietitian_profile_providers.dart';
import '../../../providers/plan_providers.dart';
import '../../charts/bars.dart';
import '../../components/buttons.dart';
import '../../components/figures.dart';
import '../../components/ink_icon.dart';
import '../../components/page.dart';
import '../../components/states.dart';
import '../../components/surfaces.dart';
import '../../data/derived.dart';
import '../../icons/ink_icons.dart';
import '../../routes.dart';
import '../library/library_screen.dart';
import '../../shell/ink_shell.dart';
import '../../theme/ink_tokens.dart';
import '../../util/format.dart';

/// Pattern: Dashboard / Overview. A bento grid to glance at the practice:
/// what is running today, who was seen lately, the week's activity, and
/// the four things a dietitian starts most.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, this.now});

  /// Fixed clock for tests and screenshots.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(planListProvider);
    final profile = ref.watch(dietitianProfileProvider).valueOrNull;
    final today = now ?? DateTime.now();
    final name = profile?.name?.trim();

    return InkRootPage(
      eyebrow: '${Fmt.weekday(today)} ${Fmt.dayMonth(today)}',
      title: 'نظرة اليوم',
      max: InkSpace.maxWide,
      onRefresh: () => ref.read(planListProvider.notifier).refresh(),
      actions: [
        InkIconButton(
          icon: InkIcons.settings,
          tooltip: 'الإعدادات',
          filled: true,
          onPressed: () => openSettings(context),
        ),
      ],
      slivers: [
        SliverInkWidth(
          max: InkSpace.maxWide,
          sliver: SliverToBoxAdapter(
            child: switch (plans) {
              AsyncData(:final value) => _Bento(
                plans: value,
                name: name,
                now: today,
              ),
              AsyncError(:final error) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InkErrorInline(
                    title: 'تعذّر تحميل الخطط',
                    error: error,
                    onRetry: () => ref.invalidate(planListProvider),
                  ),
                  const SizedBox(height: InkSpace.s4),
                  const _QuickActions(columns: 2),
                ],
              ),
              _ => const DelayedReveal(child: _BentoSkeleton()),
            },
          ),
        ),
      ],
    );
  }
}

/// Lays the tiles out by available width: one column on phones (two
/// medium tiles side by side), hero beside the medium tiles from 600 pt.
class _Bento extends StatelessWidget {
  const _Bento({required this.plans, required this.name, required this.now});

  final List<Plan> plans;
  final String? name;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final running = [
      for (final p in plans)
        if (PlanTiming.of(p, now: now).isRunning) p,
    ];
    final createdToday = plans.where((p) {
      final c = p.createdAt?.toLocal();
      return c != null &&
          c.year == now.year &&
          c.month == now.month &&
          c.day == now.day;
    }).length;
    final patients = groupPatients(plans);
    final week = lastSevenDays(plans, now: now);

    final hero = _HeroTile(
      name: name,
      now: now,
      running: running.length,
      createdToday: createdToday,
      empty: plans.isEmpty,
    );
    final progress = _InProgressTile(running: running, now: now);
    final recent = _RecentPatientsTile(patients: patients);
    final chart = _WeekTile(days: week.days, counts: week.counts);
    const gap = SizedBox.square(dimension: InkSpace.s3);

    return LayoutBuilder(
      builder: (context, box) {
        final big = largeText(context);
        if (box.maxWidth >= 600 && !big) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 3, child: hero),
                    gap,
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: progress),
                          gap,
                          Expanded(child: recent),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              gap,
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 3, child: chart),
                    gap,
                    const Expanded(flex: 2, child: _QuickActions(columns: 2)),
                  ],
                ),
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            hero,
            gap,
            if (big) ...[
              progress,
              gap,
              recent,
            ] else
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: progress),
                    gap,
                    Expanded(child: recent),
                  ],
                ),
              ),
            gap,
            chart,
            gap,
            _QuickActions(columns: box.maxWidth >= 480 && !big ? 4 : 2),
          ],
        );
      },
    );
  }
}

class _HeroTile extends StatelessWidget {
  const _HeroTile({
    required this.name,
    required this.now,
    required this.running,
    required this.createdToday,
    required this.empty,
  });

  final String? name;
  final DateTime now;
  final int running;
  final int createdToday;
  final bool empty;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final greet = name == null || name!.isEmpty
        ? Fmt.greeting(now)
        : '${Fmt.greeting(now)}، $name';
    return InkTile(
      tone: InkTileTone.brand,
      padding: const EdgeInsetsDirectional.fromSTEB(
        InkSpace.s6,
        InkSpace.s6,
        InkSpace.s6,
        InkSpace.s5,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(greet, style: t.bodyStrong.copyWith(color: c.onBrand)),
          const SizedBox(height: InkSpace.s6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // The hero number: lime on brand, the loudest thing here.
              CountUp(
                value: running.toDouble(),
                style: t.hero.copyWith(color: c.accent),
                semanticsSuffix: ' خطط جارية اليوم',
              ),
              const SizedBox(width: InkSpace.s3),
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: InkSpace.s2),
                  child: Text(
                    running == 1 ? 'خطة جارية اليوم' : 'خطط جارية اليوم',
                    style: t.bodyStrong.copyWith(color: c.onBrand),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: InkSpace.s2),
          if (empty)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: InkSpace.s2),
              child: Wrap(
                spacing: InkSpace.s3,
                runSpacing: InkSpace.s2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'لا خطط بعد.',
                    style: t.body.copyWith(color: c.onBrandMuted),
                  ),
                  InkButton(
                    label: 'أنشئ أول خطة',
                    icon: InkIcons.plus,
                    kind: InkButtonKind.accent,
                    compact: true,
                    onPressed: () => openNewPlan(context, newPatient: true),
                  ),
                ],
              ),
            )
          else
            Text(
              createdToday == 0
                  ? 'لم تُنشأ خطط جديدة اليوم'
                  : 'أنشأت اليوم ${Fmt.plans(createdToday)}',
              style: t.caption.copyWith(color: c.onBrandMuted),
            ),
        ],
      ),
    );
  }
}

class _InProgressTile extends StatelessWidget {
  const _InProgressTile({required this.running, required this.now});

  final List<Plan> running;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final shown = running.take(3).toList();
    return InkTile(
      padding: const EdgeInsetsDirectional.all(InkSpace.s4),
      onTap: () => InkShellScope.maybeOf(context)?.select(InkTab.plans),
      semanticLabel: 'خطط قيد التنفيذ: ${running.length}. فتح الخطط',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('قيد التنفيذ', style: t.captionStrong.copyWith(color: c.inkMuted)),
            Text('${running.length}', style: t.title, textDirection: TextDirection.ltr),
            const SizedBox(height: InkSpace.s2),
            if (shown.isEmpty)
              Text('لا خطط جارية', style: t.caption.copyWith(color: c.inkMuted))
            else
              for (final p in shown) ...[
                Text(
                  p.patientName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.caption,
                ),
                const SizedBox(height: 2),
                MeterBar(
                  value: PlanTiming.of(p, now: now).dayIndex!.toDouble(),
                  target: p.durationDays.toDouble(),
                  color: c.progress,
                  height: 5,
                ),
                const SizedBox(height: InkSpace.s2),
              ],
          ],
        ),
      ),
    );
  }
}

class _RecentPatientsTile extends StatelessWidget {
  const _RecentPatientsTile({required this.patients});

  final List<Patient> patients;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    return InkTile(
      tone: InkTileTone.inverse,
      padding: const EdgeInsetsDirectional.all(InkSpace.s4),
      onTap: () => InkShellScope.maybeOf(context)?.select(InkTab.patients),
      semanticLabel: '${Fmt.patients(patients.length)}. فتح المرضى',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'المرضى',
              style: t.captionStrong.copyWith(color: c.onInverseMuted),
            ),
            Text(
              '${patients.length}',
              style: t.title.copyWith(color: c.accent),
              textDirection: TextDirection.ltr,
            ),
            const SizedBox(height: InkSpace.s3),
            if (patients.isEmpty)
              Text(
                'لا مرضى بعد',
                style: t.caption.copyWith(color: c.onInverseMuted),
              )
            else
              AvatarStack(
                names: [for (final p in patients) p.name],
                ring: c.inverse,
                size: 36,
              ),
            const SizedBox(height: InkSpace.s2),
            if (patients.isNotEmpty)
              Text(
                'آخرهم ${patients.first.name}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.caption.copyWith(color: c.onInverseMuted),
              ),
          ],
        ),
      ),
    );
  }
}

class _WeekTile extends StatelessWidget {
  const _WeekTile({required this.days, required this.counts});

  final List<DateTime> days;
  final List<int> counts;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final total = counts.fold<int>(0, (a, b) => a + b);
    return InkTile(
      padding: const EdgeInsetsDirectional.all(InkSpace.s5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: Text('آخر 7 أيام', style: t.section)),
              Text(
                Fmt.plans(total),
                style: t.captionStrong.copyWith(color: c.inkMuted),
              ),
            ],
          ),
          const SizedBox(height: InkSpace.s4),
          WeekBars(
            days: days,
            counts: counts,
            barColor: c.sunken,
            todayColor: c.progress,
            labelColor: c.inkMuted,
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.columns});

  /// 4 in a row, or 2×2. Decided by the bento's LayoutBuilder, because
  /// this sits inside IntrinsicHeight, which a LayoutBuilder cannot.
  final int columns;

  @override
  Widget build(BuildContext context) {
    final entries = <(InkIcons, String, VoidCallback)>[
      (InkIcons.calculator, 'حساب سريع', () => openCalculator(context)),
      (InkIcons.plans, 'خطة جديدة', () => openNewPlan(context)),
      (InkIcons.apple, 'صنف جديد', () => openNewFood(context)),
      (
        InkIcons.recipes,
        'الوصفات',
        () => openLibrary(context, LibraryKind.recipes),
      ),
    ];
    final rows = [
      for (var i = 0; i < entries.length; i += columns)
        entries.sublist(i, (i + columns).clamp(0, entries.length)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (r, row) in rows.indexed) ...[
          if (r > 0) const SizedBox(height: InkSpace.s3),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, (icon, label, onTap)) in row.indexed) ...[
                  if (i > 0) const SizedBox(width: InkSpace.s3),
                  Expanded(
                    child: _QuickTile(icon: icon, label: label, onTap: onTap),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({required this.icon, required this.label, required this.onTap});

  final InkIcons icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    return InkTile.card(
      onTap: onTap,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: InkSpace.s3,
        vertical: InkSpace.s4,
      ),
      semanticLabel: label,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkIcon(icon),
            const SizedBox(height: InkSpace.s4),
            Text(label, style: t.captionStrong, maxLines: 2),
          ],
        ),
      ),
    );
  }
}

/// The bento in outline, same proportions as the loaded grid.
class _BentoSkeleton extends StatelessWidget {
  const _BentoSkeleton();

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 210,
          decoration: BoxDecoration(color: c.brand, borderRadius: InkSpace.tileRadius),
          padding: const EdgeInsetsDirectional.all(InkSpace.s6),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Skeleton(width: 140, onBrand: true),
              Spacer(),
              Skeleton(width: 96, height: 56, onBrand: true),
            ],
          ),
        ),
        const SizedBox(height: InkSpace.s3),
        const Row(
          children: [
            Expanded(child: Skeleton(height: 150, radius: InkSpace.tileRadius)),
            SizedBox(width: InkSpace.s3),
            Expanded(child: Skeleton(height: 150, radius: InkSpace.tileRadius)),
          ],
        ),
        const SizedBox(height: InkSpace.s3),
        const Skeleton(height: 190, radius: InkSpace.tileRadius),
      ],
    );
  }
}
