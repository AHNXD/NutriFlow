import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/measurement_kind.dart';
import 'package:nutri_flow/core/models/patient_measurement.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_timing.dart';
import 'package:nutri_flow/core/nutrition/body_metrics.dart';
import 'package:nutri_flow/core/nutrition/nutrition_math.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/data/providers/patient_entries.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/patients/measurement_metrics.dart';
import 'package:nutri_flow/features/patients/measurement_sheet.dart';
import 'package:nutri_flow/features/patients/patient_form_sheet.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/routing/routes.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/brand.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/charts/bars.dart';
import 'package:nutri_flow/widgets/charts/line.dart';
import 'package:nutri_flow/widgets/charts/ring.dart';
import 'package:nutri_flow/widgets/figures.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/ink_open.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// Pattern: Detail / Record. One patient: a collapsing brand header with
/// their key numbers, then details, needs, plans, measurements and notes.
class PatientProfileScreen extends ConsumerWidget {
  const PatientProfileScreen({required this.patientId, super.key});

  final String patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final patients = ref.watch(patientEntryProvider(patientId));
    final entry = patients.valueOrNull;
    return Scaffold(
      body: switch (patients) {
        _ when entry != null => _Profile(patient: entry),
        AsyncError(:final error) => SafeArea(
          child: Column(
            children: [
              const InkTopBar(),
              InkWidth(
                child: InkErrorInline(
                  title: l10n.patientsLoadOneFailed,
                  error: error,
                  onRetry: () {
                    ref
                      ..invalidate(patientListProvider)
                      ..invalidate(patientPlansProvider)
                      ..invalidate(patientEntryProvider(patientId));
                  },
                ),
              ),
            ],
          ),
        ),
        AsyncData() => SafeArea(
          child: Column(
            children: [
              const InkTopBar(),
              InkWidth(
                child: InkEmpty(
                  line: l10n.patientsGone,
                  actionLabel: l10n.actionBack,
                  actionIcon: InkIcons.arrowLeft,
                  onAction: () => Navigator.of(context).maybePop(),
                ),
              ),
            ],
          ),
        ),
        _ => const SafeArea(
          child: Column(
            children: [
              InkTopBar(),
              Padding(
                padding: EdgeInsetsDirectional.all(InkSpace.gutter),
                child: Skeleton(height: 220, radius: InkSpace.tileRadius),
              ),
            ],
          ),
        ),
      },
    );
  }
}

class _Profile extends ConsumerWidget {
  const _Profile({required this.patient});

  final PatientEntry patient;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final record = patient.record;
    final withTargets = patient.latestWithTargets;
    final running = patient.plans
        .map((p) => (p, PlanTiming.of(p)))
        .where((x) => x.$2.isRunning)
        .firstOrNull;
    final measurements = ref.watch(measurementsProvider(patient.id));
    final visits = measurements.valueOrNull ?? const <PatientMeasurement>[];
    final age = record.ageOn(DateTime.now());
    final details = [
      if (age != null) l10n.patientsAgeYears(age),
      if (record.sex != null) record.sex!.label(l10n),
      if (record.heightCm != null)
        l10n.patientsHeightCm(Format.num(record.heightCm!)),
      if (record.goal != null) record.goal!.label(l10n),
      if ((record.phone ?? '').isNotEmpty) Format.ltr(record.phone!),
    ];

    return CustomScrollView(
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: _Header(
            patient: patient,
            running: running?.$2,
            topInset: MediaQuery.paddingOf(context).top,
            textScale: MediaQuery.textScalerOf(context).scale(1),
            onEdit: () => showPatientFormSheet(context, existing: record),
          ),
        ),
        SliverInkWidth(
          sliver: SliverList.list(
            children: [
              const SizedBox(height: InkSpace.s4),
              if (details.isEmpty)
                InkButton.ghost(
                  label: l10n.patientsAddDetails,
                  icon: InkIcons.edit,
                  compact: true,
                  onPressed: () =>
                      showPatientFormSheet(context, existing: record),
                )
              else
                Text(
                  details.join(' · '),
                  style: t.bodyStrong.copyWith(color: c.inkMuted),
                ),
              InkSectionHeader(
                l10n.patientsNeeds,
                trailing: InkButton.ghost(
                  label: withTargets == null
                      ? l10n.patientsCalculate
                      : l10n.patientsRecalculate,
                  icon: InkIcons.calculator,
                  compact: true,
                  onPressed: () => openCalculator(
                    context,
                    patient: record,
                    latestWeight: BodyMetrics.latest(
                      visits,
                      MeasurementKind.weight,
                    ),
                    latestHeight: BodyMetrics.latest(
                      visits,
                      MeasurementKind.height,
                    ),
                  ),
                ),
              ),
              if (withTargets == null)
                InkTile.card(
                  child: Text(
                    l10n.patientsNeedsEmpty,
                    style: t.body.copyWith(color: c.inkMuted),
                  ),
                )
              else
                _NeedsCard(plan: withTargets),
              InkSectionHeader(
                l10n.navPlans,
                trailing: Text(
                  patient.plans.isEmpty ? '' : l10n.plans(patient.plans.length),
                  style: t.captionStrong.copyWith(color: c.inkMuted),
                ),
              ),
            ],
          ),
        ),
        SliverToBoxAdapter(
          child: InkWidth(
            padded: false,
            child: SizedBox(
              // Grows with the text so large text never clips the cards.
              height: MediaQuery.textScalerOf(context).scale(168),
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: InkSpace.gutter,
                ),
                children: [
                  for (final p in patient.plans) ...[
                    _PlanCard(plan: p),
                    const SizedBox(width: InkSpace.s3),
                  ],
                  _NewPlanCard(patientId: patient.id, name: patient.name),
                ],
              ),
            ),
          ),
        ),
        SliverInkWidth(
          sliver: SliverList.list(
            children: [
              InkSectionHeader(
                l10n.patientsMeasurements,
                trailing: InkButton.ghost(
                  label: l10n.patientsAddMeasurement,
                  icon: InkIcons.plus,
                  compact: true,
                  onPressed: () => unawaited(
                    showMeasurementSheet(
                      context,
                      patientId: patient.id,
                      recordHeightCm: record.heightCm,
                    ),
                  ),
                ),
              ),
              switch (measurements) {
                AsyncData(:final value) when value.isEmpty => InkTile.card(
                  child: Text(
                    l10n.patientsMeasurementsEmpty,
                    style: t.body.copyWith(color: c.inkMuted),
                  ),
                ),
                AsyncData(:final value) => _Measurements(
                  items: value,
                  patient: patient,
                ),
                AsyncError(:final error) => InkErrorInline(
                  title: l10n.patientsMeasurementsLoadFailed,
                  error: error,
                  onRetry: () =>
                      ref.invalidate(measurementsProvider(patient.id)),
                ),
                _ => const Skeleton(height: 160, radius: InkSpace.tileRadius),
              },
              InkSectionHeader(l10n.patientsNotes),
              _Notes(patient: patient),
              const SizedBox(height: InkSpace.s12),
            ],
          ),
        ),
      ],
    );
  }
}

/// The latest weight, BMI, waist, waist-to-hip ratio and body fat, each
/// with its change since the visit before and since the first, and the
/// way to the whole history.
class _Measurements extends StatelessWidget {
  const _Measurements({required this.items, required this.patient});

  final List<PatientMeasurement> items;
  final PatientEntry patient;

  static const _summary = <Metric>[
    KindMetric(MeasurementKind.weight),
    BmiMetric(),
    KindMetric(MeasurementKind.waist),
    WhrMetric(),
    KindMetric(MeasurementKind.bodyFat),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final ordered = BodyMetrics.sorted(items);
    final histories = [
      for (final m in _summary)
        if (MetricHistory.of(
              m,
              ordered,
              recordHeightCm: patient.record.heightCm,
            )
            case final h when h.hasAny)
          h,
    ];
    final weights = histories
        .where(
          (h) => switch (h.metric) {
            KindMetric(kind: MeasurementKind.weight) => true,
            _ => false,
          },
        )
        .firstOrNull
        ?.points;
    return InkTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.measureLatestVisit(l10n.dayMonthYear(ordered.last.measuredOn)),
            style: t.captionStrong.copyWith(color: c.inkMuted),
          ),
          if (histories.isNotEmpty) ...[
            const SizedBox(height: InkSpace.s3),
            LayoutBuilder(
              builder: (context, box) {
                final columns = box.maxWidth >= 280 && !largeText(context)
                    ? 2
                    : 1;
                const gap = InkSpace.s4;
                final width = (box.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: InkSpace.s4,
                  children: [
                    for (final h in histories)
                      SizedBox(
                        width: width,
                        child: MetricReadout(
                          key: ValueKey('latest-${h.metric.key}'),
                          history: h,
                          latestVisit: ordered.last.measuredOn,
                          extra: h.metric is BmiMetric
                              ? NutritionMath.bmiBand(
                                  h.change!.latest.value,
                                ).label(l10n)
                              : null,
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
          if (weights != null && weights.length > 1) ...[
            const SizedBox(height: InkSpace.s4),
            TrendLine(
              scene: LineScene(
                values: [for (final p in weights) p.value],
                line: c.progress,
                fill: c.progress.withValues(alpha: 0.18),
                dot: c.progress,
                grid: c.hairline,
              ),
              semanticLabel: l10n.patientsWeightTrend(
                Format.num(weights.first.value),
                Format.num(weights.last.value),
                weights.length,
              ),
            ),
          ],
          const SizedBox(height: InkSpace.s4),
          InkButton.secondary(
            label: l10n.measureHistory,
            icon: InkIcons.listChecks,
            expand: true,
            onPressed: () => unawaited(openMeasurements(context, patient.id)),
          ),
        ],
      ),
    );
  }
}

/// Brand header: big name and three numerals when open; collapses to the
/// back button and the name in one line.
class _Header extends SliverPersistentHeaderDelegate {
  _Header({
    required this.patient,
    required this.running,
    required this.topInset,
    required this.textScale,
    required this.onEdit,
  });

  final VoidCallback onEdit;
  final PatientEntry patient;
  final PlanTiming? running;
  final double topInset;
  final double textScale;

  @override
  double get minExtent => topInset + 64;
  @override
  double get maxExtent => topInset + 64 + 150 * math.max(1, textScale);

  @override
  bool shouldRebuild(_Header old) =>
      old.patient != patient ||
      old.topInset != topInset ||
      old.textScale != textScale;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final t = context.type;
    final range = maxExtent - minExtent;
    final open = range <= 0 ? 1.0 : (1 - shrink / range).clamp(0.0, 1.0);
    // The band mark shows in the open half of the collapse, the small
    // name in the closed half; the big name covers the hand-over.
    final markShown = (open * 2 - 1).clamp(0.0, 1.0);
    final smallNameShown = (1 - open * 2).clamp(0.0, 1.0);
    final sinceLast = patient.lastSeen == null
        ? null
        : DateTime.now().difference(patient.lastSeen!).inDays;
    final stats = [
      ('${patient.plans.length}', l10n.patientsStatPlans(patient.plans.length)),
      ('${patient.totalDays}', l10n.patientsStatPlannedDays(patient.totalDays)),
      if (running != null)
        ('${running!.dayIndex}/${running!.total}', l10n.patientsStatCurrentDay)
      else if (sinceLast != null)
        ('$sinceLast', l10n.patientsStatDaysSinceLastPlan(sinceLast)),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.brand,
        borderRadius: const BorderRadius.vertical(bottom: InkSpace.tile),
      ),
      child: Padding(
        padding: EdgeInsetsDirectional.only(top: topInset),
        child: ClipRect(
          child: Stack(
            children: [
              PositionedDirectional(
                start: InkSpace.s2,
                end: InkSpace.s2,
                top: InkSpace.s2,
                child: Row(
                  children: [
                    InkBackButton(
                      color: c.onBrand,
                      background: c.onBrand.withValues(alpha: 0.12),
                    ),
                    const SizedBox(width: InkSpace.s2),
                    // On the brand band: the mono-reverse (white) mark,
                    // while the header is open. The mark is the letter
                    // nun, so it fades and its slot closes before the
                    // small name below starts to show: the two never
                    // read as one word.
                    if (markShown > 0)
                      ClipRect(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          widthFactor: markShown,
                          child: Opacity(
                            opacity: markShown,
                            child: const Padding(
                              padding: EdgeInsetsDirectional.only(
                                end: InkSpace.s2,
                              ),
                              child: BrandMark(reverse: true),
                            ),
                          ),
                        ),
                      ),
                    Expanded(
                      child: Opacity(
                        opacity: smallNameShown,
                        child: Text(
                          patient.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodyStrong.copyWith(color: c.onBrand),
                        ),
                      ),
                    ),
                    InkIconButton(
                      icon: InkIcons.edit,
                      tooltip: l10n.patientsEditRecord,
                      color: c.onBrand,
                      background: c.onBrand.withValues(alpha: 0.12),
                      onPressed: onEdit,
                    ),
                  ],
                ),
              ),
              if (open > 0.05)
                PositionedDirectional(
                  start: InkSpace.gutter,
                  end: InkSpace.gutter,
                  bottom: InkSpace.s5,
                  child: Opacity(
                    opacity: open,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            patient.name,
                            maxLines: 2,
                            style: t.title.copyWith(color: c.onBrand),
                          ),
                        ),
                        const SizedBox(height: InkSpace.s3),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (final (i, (value, label)) in stats.indexed)
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      child: Text(
                                        value,
                                        textDirection: TextDirection.ltr,
                                        style: (i == 0 ? t.hero : t.title)
                                            .copyWith(
                                              color: i == 0
                                                  ? c.onBrandAccent
                                                  : c.onBrand,
                                            ),
                                      ),
                                    ),
                                    Text(
                                      label,
                                      style: t.caption.copyWith(
                                        color: c.onBrandMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NeedsCard extends StatelessWidget {
  const _NeedsCard({required this.plan});

  /// The newest plan with targets (columns from the calculator).
  final Plan plan;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final t = context.type;
    final kcal = plan.targetKcal!;
    final macros =
        plan.targetProteinG != null &&
        plan.targetCarbG != null &&
        plan.targetFatG != null;
    final kcalOf = {
      Macro.protein: (plan.targetProteinG ?? 0) * 4.0,
      Macro.carbs: (plan.targetCarbG ?? 0) * 4.0,
      Macro.fat: (plan.targetFatG ?? 0) * 9.0,
    };
    final total = kcalOf.values.fold<double>(0, (a, b) => a + b);
    return InkTile(
      child: Row(
        children: [
          InkRing(
            size: 112,
            semanticLabel: l10n.patientsNeedsSemantics(kcal),
            scene: RingScene(
              segments: [
                if (macros && total > 0)
                  for (final m in Macro.values)
                    RingSegment(kcalOf[m]! / total, m.fill(c))
                else
                  RingSegment(1, c.progress),
              ],
              track: c.sunken,
              stroke: 12,
              gap: 0.08,
            ),
            // Scales down inside the ring at large text instead of
            // spilling out of it.
            child: Padding(
              padding: const EdgeInsetsDirectional.all(InkSpace.s5),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CountUp(value: kcal.toDouble(), style: t.number),
                    Text(
                      l10n.unitKcal,
                      style: t.caption.copyWith(color: c.inkMuted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: InkSpace.s5),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (macros) ...[
                  MacroSplitBar(shares: kcalOf, height: 10),
                  const SizedBox(height: InkSpace.s3),
                  for (final (m, g) in [
                    (Macro.protein, plan.targetProteinG!),
                    (Macro.carbs, plan.targetCarbG!),
                    (Macro.fat, plan.targetFatG!),
                  ])
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        bottom: InkSpace.s1,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: m.fill(c),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: InkSpace.s2),
                          Expanded(
                            child: Text(_macroName(m, l10n), style: t.caption),
                          ),
                          Text(
                            l10n.patientsGrams(g),
                            style: t.numberSmall.copyWith(color: m.text(c)),
                          ),
                        ],
                      ),
                    ),
                ] else
                  Text(
                    l10n.patientsKcalOnly,
                    style: t.caption.copyWith(color: c.inkMuted),
                  ),
                if (plan.createdAt != null)
                  Text(
                    l10n.patientsFromPlan(l10n.dayMonth(plan.createdAt!)),
                    style: t.caption.copyWith(color: c.inkMuted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A macronutrient's short name in the needs card.
String _macroName(Macro m, AppLocalizations l10n) => switch (m) {
  Macro.protein => l10n.macroProtein,
  Macro.carbs => l10n.patientsMacroCarbs,
  Macro.fat => l10n.macroFat,
};

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan});

  final Plan plan;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final t = context.type;
    final timing = PlanTiming.of(plan);
    final createdAt = plan.createdAt;
    final created = createdAt == null ? '' : l10n.dayMonth(createdAt);
    final status = timing.isRunning
        ? l10n.patientsPlanDayOf(timing.dayIndex!, timing.total)
        : timing.isFinished
        ? l10n.patientsPlanFinished
        : l10n.days(plan.durationDays);
    return SizedBox(
      width: 200,
      child: InkOpen(
        radius: InkSpace.tileRadius,
        closed: (context, open) => InkTile(
          onTap: open,
          tone: timing.isRunning ? InkTileTone.brand : InkTileTone.surface,
          padding: const EdgeInsetsDirectional.all(InkSpace.s4),
          semanticLabel: createdAt == null
              ? l10n.patientsPlanCardSemanticsUndated(status)
              : l10n.patientsPlanCardSemantics(created, status),
          child: ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  createdAt == null ? l10n.patientsPlan : created,
                  style: t.captionStrong.copyWith(
                    color: timing.isRunning ? c.onBrandMuted : c.inkMuted,
                  ),
                ),
                Text(
                  status,
                  style: t.section.copyWith(
                    color: timing.isRunning ? c.onBrand : c.ink,
                  ),
                ),
                MeterBar(
                  value: (timing.dayIndex ?? 0)
                      .clamp(0, timing.total)
                      .toDouble(),
                  target: timing.total.toDouble(),
                  color: timing.isRunning ? c.onBrandAccent : c.inkMuted,
                  track: timing.isRunning
                      ? c.onBrand.withValues(alpha: 0.15)
                      : c.sunken,
                  height: 6,
                ),
                Text(
                  [
                    l10n.days(plan.durationDays),
                    if (plan.fastingHours case final hours?)
                      l10n.patientsFastingHours(hours),
                  ].join(' · '),
                  style: t.caption.copyWith(
                    color: timing.isRunning ? c.onBrandMuted : c.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
        open: (_) => _PlanRouteShim(planId: plan.id),
      ),
    );
  }
}

/// Opens the builder through the routes module (no screen imports here).
class _PlanRouteShim extends StatelessWidget {
  const _PlanRouteShim({required this.planId});
  final String planId;
  @override
  Widget build(BuildContext context) => planBuilderFor(planId);
}

class _NewPlanCard extends StatelessWidget {
  const _NewPlanCard({required this.patientId, required this.name});

  final String patientId;
  final String name;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    return SizedBox(
      width: 140,
      child: InkTile(
        tone: InkTileTone.sunken,
        padding: const EdgeInsetsDirectional.all(InkSpace.s4),
        onTap: () => openNewPlan(context, patientId: patientId),
        semanticLabel: l10n.patientsNewPlanFor(name),
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const InkIcon(InkIcons.plus, size: 28),
              Text(l10n.actionNewPlan, style: t.bodyStrong),
            ],
          ),
        ),
      ),
    );
  }
}

class _Notes extends StatelessWidget {
  const _Notes({required this.patient});

  final PatientEntry patient;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final plan = patient.latest;
    final planCreated = plan?.createdAt;
    final planDate = planCreated == null ? null : l10n.dayMonth(planCreated);
    final notes = [
      if ((patient.record.notes ?? '').trim().isNotEmpty)
        (l10n.patientsAboutPatient, patient.record.notes!.trim()),
      if (plan?.generalNotes?.trim() case final general?
          when general.isNotEmpty)
        (
          planDate == null
              ? l10n.patientsFromPlanUndated
              : l10n.patientsFromPlan(planDate),
          general,
        ),
      if (plan?.fastingNotes?.trim() case final fasting?
          when fasting.isNotEmpty)
        (l10n.patientsFastingNotes, fasting),
    ];
    if (notes.isEmpty) {
      return Text(
        l10n.patientsNoNotes,
        style: t.body.copyWith(color: c.inkMuted),
      );
    }
    return InkGroup(
      children: [
        for (final (label, text) in notes)
          Padding(
            padding: const EdgeInsetsDirectional.all(InkSpace.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: t.captionStrong.copyWith(color: c.inkMuted)),
                const SizedBox(height: InkSpace.s1),
                Text(text, style: t.body),
              ],
            ),
          ),
      ],
    );
  }
}
