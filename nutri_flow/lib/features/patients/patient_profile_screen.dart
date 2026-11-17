import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/patient_measurement.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_timing.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/data/providers/patient_entries.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/patients/patient_form_sheet.dart';
import 'package:nutri_flow/routing/routes.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/charts/bars.dart';
import 'package:nutri_flow/widgets/charts/line.dart';
import 'package:nutri_flow/widgets/charts/ring.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/figures.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/ink_open.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// Pattern: Detail / Record. One patient: a collapsing brand header with
/// their key numbers, then details, needs, plans, measurements and notes.
class PatientProfileScreen extends ConsumerWidget {
  const PatientProfileScreen({required this.patientId, super.key});

  final String patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final patients = ref.watch(patientsProvider);
    final entry = patients.valueOrNull
        ?.where((p) => p.id == patientId)
        .firstOrNull;
    return Scaffold(
      body: switch (patients) {
        _ when entry != null => _Profile(patient: entry),
        AsyncError(:final error) => SafeArea(
          child: Column(
            children: [
              const InkTopBar(),
              InkWidth(
                child: InkErrorInline(
                  title: 'تعذّر تحميل المريض',
                  error: error,
                  onRetry: () {
                    ref
                      ..invalidate(patientListProvider)
                      ..invalidate(planListProvider);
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
                  line: 'لم يعد هذا المريض موجودًا.',
                  actionLabel: 'رجوع',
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
    final t = context.type;
    final c = context.ink;
    final record = patient.record;
    final withTargets = patient.latestWithTargets;
    final running = patient.plans
        .map((p) => (p, PlanTiming.of(p)))
        .where((x) => x.$2.isRunning)
        .firstOrNull;
    final measurements = ref.watch(measurementsProvider(patient.id));
    final latestWeight = measurements.valueOrNull
        ?.lastWhere((m) => m.weightKg != null, orElse: () => _noMeasurement)
        .weightKg;
    final age = record.ageOn(DateTime.now());
    final details = [
      if (age != null) '$age سنة',
      if (record.sex != null) record.sex!.labelAr,
      if (record.heightCm != null) '${Format.num(record.heightCm!)} سم',
      if (record.goal != null) record.goal!.labelAr,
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
                  label: 'أضف العمر والطول والهدف',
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
                'الاحتياجات',
                trailing: InkButton.ghost(
                  label: withTargets == null ? 'احسب' : 'إعادة الحساب',
                  icon: InkIcons.calculator,
                  compact: true,
                  onPressed: () => openCalculator(
                    context,
                    patient: record,
                    latestWeightKg: latestWeight,
                  ),
                ),
              ),
              if (withTargets == null)
                InkTile.card(
                  child: Text(
                    'لم تُحسب احتياجاته بعد. '
                    'احسبها ثم «استخدمها في خطة» لتظهر هنا.',
                    style: t.body.copyWith(color: c.inkMuted),
                  ),
                )
              else
                _NeedsCard(plan: withTargets),
              InkSectionHeader(
                'الخطط',
                trailing: Text(
                  patient.plans.isEmpty
                      ? ''
                      : Format.plans(patient.plans.length),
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
              height:
                  168 *
                  MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.8),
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
                'القياسات',
                trailing: InkButton.ghost(
                  label: 'إضافة قياس',
                  icon: InkIcons.plus,
                  compact: true,
                  onPressed: () => _addMeasurement(context, patient.id),
                ),
              ),
              switch (measurements) {
                AsyncData(:final value) when value.isEmpty => InkTile.card(
                  child: Text(
                    'لا قياسات بعد. '
                    'سجّل الوزن في كل زيارة ليظهر تطوّره هنا.',
                    style: t.body.copyWith(color: c.inkMuted),
                  ),
                ),
                AsyncData(:final value) => _Measurements(items: value),
                AsyncError(:final error) => InkErrorInline(
                  title: 'تعذّر تحميل القياسات',
                  error: error,
                  onRetry: () =>
                      ref.invalidate(measurementsProvider(patient.id)),
                ),
                _ => const Skeleton(height: 160, radius: InkSpace.tileRadius),
              },
              const InkSectionHeader('الملاحظات'),
              _Notes(patient: patient),
              const SizedBox(height: InkSpace.s12),
            ],
          ),
        ),
      ],
    );
  }
}

final _noMeasurement = PatientMeasurement(
  id: '',
  patientId: '',
  measuredOn: DateTime(1900),
);

Future<void> _addMeasurement(BuildContext context, String patientId) =>
    showInkSheet<void>(
      context,
      builder: (_) => _MeasurementSheet(patientId: patientId),
    );

/// The weight trend, the latest values with their change, and the history.
class _Measurements extends ConsumerWidget {
  const _Measurements({required this.items});

  final List<PatientMeasurement> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.type;
    final c = context.ink;
    final weights = [
      for (final m in items)
        if (m.weightKg != null) m,
    ];
    final last = weights.lastOrNull;
    final first = weights.firstOrNull;
    final delta = last == null || first == null
        ? null
        : last.weightKg! - first.weightKg!;
    final sign = (delta ?? 0) <= 0 ? '−' : '+';
    final change = delta == null
        ? ''
        : Format.ltr('$sign${Format.num(delta.abs())}');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (last != null)
          InkTile(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      Format.num(last.weightKg!),
                      textDirection: TextDirection.ltr,
                      style: t.title,
                    ),
                    const SizedBox(width: InkSpace.s1),
                    Text('كغ', style: t.caption.copyWith(color: c.inkMuted)),
                    const Spacer(),
                    if (delta != null && weights.length > 1)
                      Text(
                        '$change كغ '
                        'منذ ${Format.dayMonth(first!.measuredOn)}',
                        style: t.captionStrong.copyWith(color: c.inkMuted),
                      ),
                  ],
                ),
                const SizedBox(height: InkSpace.s3),
                if (weights.length > 1)
                  TrendLine(
                    scene: LineScene(
                      values: [for (final m in weights) m.weightKg!],
                      line: c.progress,
                      fill: c.progress.withValues(alpha: 0.18),
                      dot: c.progress,
                      grid: c.hairline,
                    ),
                    semanticLabel:
                        'الوزن من ${Format.num(first!.weightKg!)} '
                        'إلى ${Format.num(last.weightKg!)} كغ '
                        'عبر ${weights.length} قياسات',
                  ),
              ],
            ),
          ),
        const SizedBox(height: InkSpace.s3),
        InkGroup(
          children: [
            for (final m in items.reversed.take(6))
              InkRow(
                title: Format.dayMonth(m.measuredOn),
                subtitle: [
                  if (m.weightKg != null) '${Format.num(m.weightKg!)} كغ',
                  if (m.waistCm != null) 'الخصر ${Format.num(m.waistCm!)} سم',
                  if (m.bodyFatPct != null)
                    'الدهون ${Format.num(m.bodyFatPct!)}٪',
                ].join(' · '),
                trailing: InkIconButton(
                  icon: InkIcons.trash,
                  tooltip: 'حذف قياس ${Format.dayMonth(m.measuredOn)}',
                  color: c.dangerText,
                  onPressed: () => unawaited(_remove(context, ref, m)),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Deletes at once, with Undo: one tap on the bin must not cost a
/// patient's record for good.
Future<void> _remove(
  BuildContext context,
  WidgetRef ref,
  PatientMeasurement m,
) async {
  final notifier = ref.read(measurementsProvider(m.patientId).notifier);
  // Taken now: the row (and maybe the whole list) is gone by the time
  // Undo is tapped.
  final messenger = ScaffoldMessenger.maybeOf(context);
  await runInk(
    context,
    () => notifier.remove(m.id),
    success: 'حُذف القياس.',
    failure: 'تعذّر الحذف.',
    onUndo: () => unawaited(_restore(notifier, messenger, m)),
  );
}

/// Adds [m] back; a failed restore is said, so a deletion never looks
/// undone when it is not.
Future<void> _restore(
  MeasurementsNotifier notifier,
  ScaffoldMessengerState? messenger,
  PatientMeasurement m,
) async {
  try {
    await notifier.add(m);
  } on Exception catch (e, s) {
    debugLog('measurement restore failed: $e\n$s');
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('تعذّر التراجع. ${describeError(e)}')),
      );
  }
}

class _MeasurementSheet extends ConsumerStatefulWidget {
  const _MeasurementSheet({required this.patientId});
  final String patientId;
  @override
  ConsumerState<_MeasurementSheet> createState() => _MeasurementSheetState();
}

class _MeasurementSheetState extends ConsumerState<_MeasurementSheet> {
  DateTime _on = DateTime.now();
  double? _weight;
  double? _waist;
  double? _fat;
  final _notes = TextEditingController();
  bool _busy = false;
  bool _empty = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final m = PatientMeasurement(
      id: '',
      patientId: widget.patientId,
      measuredOn: _on,
      weightKg: _weight,
      waistCm: _waist,
      bodyFatPct: _fat,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    );
    if (!m.hasValue) {
      setState(() => _empty = true);
      return;
    }
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    final ok = await runInk(
      context,
      () => ref.read(measurementsProvider(widget.patientId).notifier).add(m),
      success: 'سُجّل القياس.',
      failure: 'تعذّر حفظ القياس.',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    return InkSheetScaffold(
      title: 'قياس جديد',
      primary: InkButton(
        label: 'حفظ القياس',
        expand: true,
        busy: _busy,
        onPressed: _save,
      ),
      children: [
        InkButton.secondary(
          label: '${Format.weekday(_on)} ${Format.dayMonth(_on)} ${_on.year}',
          icon: InkIcons.calendar,
          expand: true,
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: _on,
              firstDate: DateTime(2000),
              lastDate: DateTime.now(),
            );
            if (picked == null || !mounted) return;
            setState(() => _on = picked);
          },
        ),
        const SizedBox(height: InkSpace.s4),
        InkStepper(
          label: 'الوزن',
          unit: 'كغ',
          value: _weight,
          step: 0.1,
          decimals: 1,
          max: 500,
          onChanged: (v) => setState(() {
            _weight = v == null || v <= 0 ? null : v;
            _empty = false;
          }),
        ),
        const SizedBox(height: InkSpace.s3),
        Row(
          children: [
            Expanded(
              child: InkStepper(
                label: 'الخصر',
                unit: 'سم',
                value: _waist,
                compact: true,
                max: 300,
                onChanged: (v) => setState(() {
                  _waist = v == null || v < 20 ? null : v;
                  _empty = false;
                }),
              ),
            ),
            const SizedBox(width: InkSpace.s2),
            Expanded(
              child: InkStepper(
                label: 'نسبة الدهون',
                unit: '٪',
                value: _fat,
                step: 0.5,
                decimals: 1,
                compact: true,
                max: 80,
                onChanged: (v) => setState(() {
                  _fat = v == null || v < 1 ? null : v;
                  _empty = false;
                }),
              ),
            ),
          ],
        ),
        if (_empty)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: InkSpace.s2),
            child: Semantics(
              liveRegion: true,
              child: Text(
                'سجّل الوزن أو الخصر أو نسبة الدهون.',
                style: t.bodyStrong.copyWith(color: c.dangerText),
              ),
            ),
          ),
        const SizedBox(height: InkSpace.s4),
        InkField(label: 'ملاحظات', controller: _notes, maxLines: 3),
      ],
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
  double get maxExtent => topInset + 64 + 150 * textScale.clamp(1.0, 2.0);

  @override
  bool shouldRebuild(_Header old) =>
      old.patient != patient ||
      old.topInset != topInset ||
      old.textScale != textScale;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    final c = context.ink;
    final t = context.type;
    final range = maxExtent - minExtent;
    final open = range <= 0 ? 1.0 : (1 - shrink / range).clamp(0.0, 1.0);
    final stats = [
      ('${patient.plans.length}', patient.plans.length == 1 ? 'خطة' : 'خطط'),
      ('${patient.totalDays}', 'يومًا مخططًا'),
      if (running != null)
        ('${running!.dayIndex}/${running!.total}', 'اليوم الحالي')
      else if (patient.lastSeen != null)
        (
          '${DateTime.now().difference(patient.lastSeen!).inDays}',
          'يومًا منذ آخر خطة',
        ),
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
                    Expanded(
                      child: Opacity(
                        opacity: 1 - open,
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
                      tooltip: 'تعديل ملف المريض',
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
            semanticLabel: 'الاحتياج $kcal سعرة يوميًا',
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
                    Text('سعرة', style: t.caption.copyWith(color: c.inkMuted)),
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
                          Expanded(child: Text(m.label, style: t.caption)),
                          Text(
                            '$g غ',
                            style: t.numberSmall.copyWith(color: m.text(c)),
                          ),
                        ],
                      ),
                    ),
                ] else
                  Text(
                    'السعرات فقط؛ لم تُحفظ الماكروز.',
                    style: t.caption.copyWith(color: c.inkMuted),
                  ),
                if (plan.createdAt != null)
                  Text(
                    'من خطة ${Format.dayMonth(plan.createdAt!)}',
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

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan});

  final Plan plan;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final timing = PlanTiming.of(plan);
    final createdAt = plan.createdAt;
    final created = createdAt == null ? '' : Format.dayMonth(createdAt);
    final status = timing.isRunning
        ? 'يوم ${timing.dayIndex} من ${timing.total}'
        : timing.isFinished
        ? 'انتهت'
        : Format.days(plan.durationDays);
    return SizedBox(
      width: 200,
      child: InkOpen(
        radius: InkSpace.tileRadius,
        closed: (context, open) => InkTile(
          onTap: open,
          tone: timing.isRunning ? InkTileTone.brand : InkTileTone.surface,
          padding: const EdgeInsetsDirectional.all(InkSpace.s4),
          semanticLabel: 'خطة $created، $status. فتح',
          child: ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  createdAt == null ? 'خطة' : created,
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
                    Format.days(plan.durationDays),
                    if (plan.fastingHours != null) 'صيام ${plan.fastingHours}',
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
    final t = context.type;
    return SizedBox(
      width: 140,
      child: InkTile(
        tone: InkTileTone.sunken,
        padding: const EdgeInsetsDirectional.all(InkSpace.s4),
        onTap: () => openNewPlan(context, patientId: patientId),
        semanticLabel: 'خطة جديدة لـ $name',
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const InkIcon(InkIcons.plus, size: 28),
              Text('خطة جديدة', style: t.bodyStrong),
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
    final t = context.type;
    final c = context.ink;
    final plan = patient.latest;
    final planCreated = plan?.createdAt;
    final planDate = planCreated == null ? null : Format.dayMonth(planCreated);
    final notes = [
      if ((patient.record.notes ?? '').trim().isNotEmpty)
        ('عن المريض', patient.record.notes!.trim()),
      if (plan?.generalNotes?.trim() case final general?
          when general.isNotEmpty)
        ('من خطة ${planDate ?? ''}'.trimRight(), general),
      if (plan?.fastingNotes?.trim() case final fasting?
          when fasting.isNotEmpty)
        ('الصيام', fasting),
    ];
    if (notes.isEmpty) {
      return Text('لا ملاحظات بعد.', style: t.body.copyWith(color: c.inkMuted));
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
