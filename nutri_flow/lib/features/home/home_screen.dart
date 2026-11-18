import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_timing.dart';
import 'package:nutri_flow/data/providers/dietitian_profile_providers.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/data/repositories/list_page.dart';
import 'package:nutri_flow/data/repositories/patient_list_entry.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/routing/app_shell.dart';
import 'package:nutri_flow/routing/library_kind.dart';
import 'package:nutri_flow/routing/routes.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/charts/bars.dart';
import 'package:nutri_flow/widgets/figures.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// Pattern: Dashboard / Overview. A bento grid to glance at the practice:
/// what is running today, who was seen lately, the week's activity, and
/// the four things a dietitian starts most.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, this.now});

  /// Fixed clock for tests and screenshots.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final today = now ?? DateTime.now();
    // Nothing on this screen reaches back further than the longest plan:
    // it reads that window of plans, not all of them.
    final since = DateTime(
      today.year,
      today.month,
      today.day - longestPlanDays,
    );
    final recent = recentPlansProvider(since);
    final plans = ref.watch(recent);
    final patients = ref.watch(recentPatientsProvider);
    final profile = ref.watch(dietitianProfileProvider).valueOrNull;
    final name = profile?.name?.trim();

    return InkRootPage(
      eyebrow: l10n.homeEyebrowDate(l10n.weekday(today), l10n.dayMonth(today)),
      title: l10n.homeTitle,
      max: InkSpace.maxWide,
      // What was loaded stays while this runs; a failure is said above it.
      onRefresh: () async {
        ref
          ..invalidate(recentPatientsProvider)
          ..invalidate(recent);
        try {
          await ref.read(recent.future);
        } on Exception catch (e, s) {
          debugLog('home: refresh failed: $e\n$s');
        }
      },
      actions: [
        InkIconButton(
          icon: InkIcons.settings,
          tooltip: l10n.homeSettings,
          filled: true,
          onPressed: () => openSettings(context),
        ),
      ],
      slivers: [
        SliverInkWidth(
          max: InkSpace.maxWide,
          sliver: SliverToBoxAdapter(
            child: switch (plans) {
              // A refresh (loading or failed) keeps what was loaded on
              // screen; a failed refresh says so above it.
              AsyncValue(valueOrNull: final value?) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (plans.error case final error?) ...[
                    InkErrorInline(
                      title: l10n.homeRefreshPlansFailed,
                      error: error,
                      onRetry: () => ref.invalidate(recentPlansProvider),
                    ),
                    const SizedBox(height: InkSpace.s4),
                  ],
                  _Bento(
                    plans: value.plans,
                    anyPlans: value.total > 0,
                    patients: patients,
                    name: name,
                    now: today,
                  ),
                ],
              ),
              AsyncError(:final error) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InkErrorInline(
                    title: l10n.homeLoadPlansFailed,
                    error: error,
                    onRetry: () => ref.invalidate(recentPlansProvider),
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
  const _Bento({
    required this.plans,
    required this.anyPlans,
    required this.patients,
    required this.name,
    required this.now,
  });

  /// Loading or failed is not "no patients": the tile says which.
  final AsyncValue<ListPage<PatientListEntry>> patients;

  /// The plans of the last [longestPlanDays] days, newest first.
  final List<Plan> plans;

  /// Whether any plan was ever made (older ones are not loaded).
  final bool anyPlans;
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
    final week = lastSevenDays(plans, now: now);

    final hero = _HeroTile(
      name: name,
      now: now,
      running: running.length,
      createdToday: createdToday,
      empty: !anyPlans,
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
              const _CalculatorTile(),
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
            const _CalculatorTile(),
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
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final t = context.type;
    final greet = name == null || name!.isEmpty
        ? l10n.greeting(now)
        : l10n.homeGreetingNamed(l10n.greeting(now), name!);
    return InkTile(
      tone: InkTileTone.hero,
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
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // The hero number: lime on brand, the loudest thing here.
                  Semantics(
                    label: l10n.homeRunningTodaySemantics(running),
                    excludeSemantics: true,
                    child: CountUp(
                      value: running.toDouble(),
                      style: t.hero.copyWith(color: c.onBrandAccent),
                    ),
                  ),
                  const SizedBox(width: InkSpace.s3),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        bottom: InkSpace.s2,
                      ),
                      child: Text(
                        l10n.homeRunningTodayLabel(running),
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
                        l10n.homeNoPlansYet,
                        style: t.body.copyWith(color: c.onBrandMuted),
                      ),
                      InkButton(
                        label: l10n.homeCreateFirstPlan,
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
                      ? l10n.homeNoPlansCreatedToday
                      : l10n.homeCreatedToday(createdToday),
                  style: t.caption.copyWith(color: c.onBrandMuted),
                ),
            ],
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
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final t = context.type;
    final shown = running.take(3).toList();
    return InkTile(
      padding: const EdgeInsetsDirectional.fromSTEB(
        InkSpace.s4,
        InkSpace.s4,
        InkSpace.s4,
        InkSpace.s2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            label: l10n.homeInProgressSemantics(running.length),
            excludeSemantics: true,
            child: InkWell(
              onTap: () => AppShellScope.maybeOf(context)?.select(AppTab.plans),
              borderRadius: InkSpace.innerRadius,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.homeInProgress,
                    style: t.captionStrong.copyWith(color: c.inkMuted),
                  ),
                  Text(
                    '${running.length}',
                    style: t.title,
                    textDirection: TextDirection.ltr,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: InkSpace.s1),
          if (shown.isEmpty)
            Text(
              l10n.homeNoRunningPlans,
              style: t.caption.copyWith(color: c.inkMuted),
            )
          else
            for (final p in shown)
              _RunningRow(
                plan: p,
                timing: PlanTiming.of(p, now: now),
              ),
        ],
      ),
    );
  }
}

/// One running plan: tap to open it.
class _RunningRow extends StatelessWidget {
  const _RunningRow({required this.plan, required this.timing});

  final Plan plan;
  final PlanTiming timing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final t = context.type;
    final day = l10n.homePlanDayOf(timing.dayIndex!, timing.total);
    return Semantics(
      button: true,
      label: l10n.homeRunningPlanSemantics(plan.patientName, day),
      excludeSemantics: true,
      child: InkWell(
        onTap: () => openPlan(context, plan.id),
        borderRadius: InkSpace.innerRadius,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(vertical: InkSpace.s2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      plan.patientName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.captionStrong,
                    ),
                  ),
                  Text(day, style: t.caption.copyWith(color: c.inkMuted)),
                ],
              ),
              const SizedBox(height: InkSpace.s1),
              MeterBar(
                value: timing.dayIndex!.toDouble(),
                target: timing.total.toDouble(),
                color: c.progress,
                height: 5,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentPatientsTile extends StatelessWidget {
  const _RecentPatientsTile({required this.patients});

  /// The patients seen most recently, and how many there are in all.
  final AsyncValue<ListPage<PatientListEntry>> patients;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final t = context.type;
    final page = patients.valueOrNull;
    final list = page?.items;
    final count = page?.total ?? 0;
    // Shown instead of the avatars; null while loading or when there are
    // patients to show.
    final state = patients.hasError && list == null
        ? l10n.homeLoadPatientsFailed
        : list != null && list.isEmpty
        ? l10n.homeNoPatientsYet
        : null;
    return InkTile(
      padding: const EdgeInsetsDirectional.all(InkSpace.s4),
      onTap: () => AppShellScope.maybeOf(context)?.select(AppTab.patients),
      semanticLabel: l10n.homePatientsTileSemantics(
        list == null ? state ?? l10n.navPatients : l10n.patients(count),
      ),
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              l10n.navPatients,
              style: t.captionStrong.copyWith(color: c.inkMuted),
            ),
            Text(
              list == null ? '—' : '$count',
              style: t.title,
              textDirection: TextDirection.ltr,
            ),
            const SizedBox(height: InkSpace.s3),
            if (state != null)
              Text(state, style: t.caption.copyWith(color: c.inkMuted))
            else if (list != null && list.isNotEmpty)
              AvatarStack(
                names: [for (final p in list) p.record.fullName],
                total: count,
                ring: c.surface,
                size: 36,
              ),
            const SizedBox(height: InkSpace.s2),
            if (list != null && list.isNotEmpty)
              Text(
                l10n.homeLatestPatient(list.first.record.fullName),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.caption.copyWith(color: c.inkMuted),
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
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final t = context.type;
    final total = counts.fold<int>(0, (a, b) => a + b);
    return InkTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: Text(l10n.homeLastSevenDays, style: t.section)),
              Text(
                l10n.plans(total),
                style: t.captionStrong.copyWith(color: c.inkMuted),
              ),
            ],
          ),
          const SizedBox(height: InkSpace.s4),
          WeekBars(
            days: days,
            counts: counts,
            barColor: c.progress,
            emptyColor: c.hairline,
            labelColor: c.inkMuted,
          ),
        ],
      ),
    );
  }
}

/// The calculator for general use: any person, no patient or plan needed.
/// Full width under the hero, so it is one tap from launch.
class _CalculatorTile extends StatelessWidget {
  const _CalculatorTile();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final t = context.type;
    return InkTile(
      tone: InkTileTone.inverse,
      padding: const EdgeInsetsDirectional.fromSTEB(
        InkSpace.s4,
        InkSpace.s4,
        InkSpace.s5,
        InkSpace.s4,
      ),
      onTap: () => openCalculator(context),
      semanticLabel: l10n.homeCalculatorSemantics,
      child: ExcludeSemantics(
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.accent,
                shape: BoxShape.circle,
              ),
              child: InkIcon(InkIcons.calculator, color: c.onAccent),
            ),
            const SizedBox(width: InkSpace.s4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.homeCalculator,
                    style: t.section.copyWith(color: c.onInverse),
                  ),
                  Text(
                    l10n.homeCalculatorLine,
                    style: t.caption.copyWith(color: c.onInverseMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: InkSpace.s3),
            // Drawn pointing right; mirrors to point left (forward) in Arabic.
            InkIcon(InkIcons.chevronRight, color: c.onInverse),
          ],
        ),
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
    final l10n = AppLocalizations.of(context);
    // The libraries plans draw on. Creating things lives in the "+"
    // sheet; these tiles are the shelves.
    final entries = <(InkIcons, String, VoidCallback)>[
      for (final kind in const [
        LibraryKind.recipes,
        LibraryKind.drinks,
        LibraryKind.supplements,
        LibraryKind.tips,
      ])
        (kind.icon, kind.label(l10n), () => openLibrary(context, kind)),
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
  const _QuickTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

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
          decoration: BoxDecoration(
            color: c.brand,
            borderRadius: InkSpace.tileRadius,
          ),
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
