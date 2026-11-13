import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/plan.dart';
import '../../../providers/plan_providers.dart';
import '../../charts/bars.dart';
import '../../charts/ring.dart';
import '../../components/buttons.dart';
import '../../components/figures.dart';
import '../../components/ink_icon.dart';
import '../../components/page.dart';
import '../../components/states.dart';
import '../../components/surfaces.dart';
import '../../data/derived.dart';
import '../../icons/ink_icons.dart';
import '../../routes.dart';
import '../../theme/ink_tokens.dart';
import '../../util/format.dart';

/// Daily needs as the v2 calculator writes them into a plan's notes
/// ("السعرات المستهدفة: 1850 …", "بروتين 120 غ · كارب 190 غ · دهون 60 غ").
/// Plans hold no structured targets, so this is read back from that text
/// and is absent for plans whose notes were written by hand.
class Needs {
  const Needs({required this.kcal, this.protein, this.carb, this.fat});

  final int kcal;
  final int? protein;
  final int? carb;
  final int? fat;

  bool get hasMacros => protein != null && carb != null && fat != null;

  static Needs? fromNotes(String? notes) {
    if (notes == null) return null;
    final k = RegExp(r'السعرات المستهدفة:\s*(\d+)').firstMatch(notes);
    if (k == null) return null;
    int? g(String name) => int.tryParse(
      RegExp('$name\\s+(\\d+)\\s*غ').firstMatch(notes)?.group(1) ?? '',
    );
    return Needs(
      kcal: int.parse(k.group(1)!),
      protein: g('بروتين'),
      carb: g('كارب'),
      fat: g('دهون'),
    );
  }
}

/// Pattern: Detail / Record. One patient: a collapsing brand header with
/// their key numbers, then needs, plans and notes.
class PatientProfileScreen extends ConsumerWidget {
  const PatientProfileScreen({super.key, required this.patientKey});

  final String patientKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final patients = ref.watch(patientsProvider);
    final patient = patients.valueOrNull
        ?.where((p) => p.key == patientKey)
        .firstOrNull;
    return Scaffold(
      body: switch (patients) {
        _ when patient != null => _Profile(patient: patient),
        AsyncError(:final error) => SafeArea(
          child: Column(
            children: [
              const InkTopBar(),
              InkWidth(
                child: InkErrorInline(
                  title: 'تعذّر تحميل المريض',
                  error: error,
                  onRetry: () => ref.invalidate(planListProvider),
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
                  line: 'لم يعد لهذا المريض أي خطة.',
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

class _Profile extends StatelessWidget {
  const _Profile({required this.patient});

  final Patient patient;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    final latest = patient.latest;
    final needs = patient.plans
        .map((p) => Needs.fromNotes(p.generalNotes))
        .whereType<Needs>()
        .firstOrNull;
    final running = patient.plans
        .map((p) => (p, PlanTiming.of(p)))
        .where((x) => x.$2.isRunning)
        .firstOrNull;
    final topInset = MediaQuery.paddingOf(context).top;

    return CustomScrollView(
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: _Header(
            patient: patient,
            running: running?.$2,
            topInset: topInset,
            textScale: MediaQuery.textScalerOf(context).scale(1),
          ),
        ),
        SliverInkWidth(
          sliver: SliverList.list(
            children: [
              InkSectionHeader(
                'الاحتياجات',
                trailing: InkButton.ghost(
                  label: needs == null ? 'احسب' : 'إعادة الحساب',
                  icon: InkIcons.calculator,
                  compact: true,
                  onPressed: () =>
                      openCalculator(context, patientName: patient.name),
                ),
              ),
              if (needs == null)
                InkTile.card(
                  child: Text(
                    'لم تُحسب احتياجاته بعد. احسبها ثم «استخدمها في خطة» لتظهر هنا.',
                    style: t.body.copyWith(color: c.inkMuted),
                  ),
                )
              else
                _NeedsCard(needs: needs),
              InkSectionHeader(
                'الخطط',
                trailing: Text(
                  Fmt.plans(patient.plans.length),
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
                  _NewPlanCard(name: patient.name),
                ],
              ),
            ),
          ),
        ),
        SliverInkWidth(
          sliver: SliverList.list(
            children: [
              const InkSectionHeader('الملاحظات'),
              _Notes(plan: latest),
              const SizedBox(height: InkSpace.s12),
            ],
          ),
        ),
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
  });

  final Patient patient;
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
  const _NeedsCard({required this.needs});

  final Needs needs;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final kcalOf = {
      Macro.protein: (needs.protein ?? 0) * 4.0,
      Macro.carbs: (needs.carb ?? 0) * 4.0,
      Macro.fat: (needs.fat ?? 0) * 9.0,
    };
    final total = kcalOf.values.fold<double>(0, (a, b) => a + b);
    return InkTile(
      padding: const EdgeInsetsDirectional.all(InkSpace.s5),
      child: Row(
        children: [
          InkRing(
            size: 112,
            semanticLabel: 'الاحتياج ${needs.kcal} سعرة يوميًا',
            scene: RingScene(
              segments: [
                if (needs.hasMacros && total > 0)
                  for (final m in Macro.values)
                    RingSegment(kcalOf[m]! / total, m.fill(c))
                else
                  RingSegment(1, c.progress),
              ],
              track: c.sunken,
              stroke: 12,
              gap: 0.08,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CountUp(value: needs.kcal.toDouble(), style: t.number),
                Text('سعرة', style: t.caption.copyWith(color: c.inkMuted)),
              ],
            ),
          ),
          const SizedBox(width: InkSpace.s5),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (needs.hasMacros) ...[
                  MacroSplitBar(shares: kcalOf, height: 10),
                  const SizedBox(height: InkSpace.s3),
                  for (final (m, g) in [
                    (Macro.protein, needs.protein!),
                    (Macro.carbs, needs.carb!),
                    (Macro.fat, needs.fat!),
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
    final status = timing.isRunning
        ? 'يوم ${timing.dayIndex} من ${timing.total}'
        : timing.isFinished
        ? 'انتهت'
        : Fmt.days(plan.durationDays);
    return SizedBox(
      width: 200,
      child: InkOpen(
        radius: InkSpace.tileRadius,
        closed: (context, open) => InkTile(
          onTap: open,
          tone: timing.isRunning ? InkTileTone.brand : InkTileTone.surface,
          padding: const EdgeInsetsDirectional.all(InkSpace.s4),
          semanticLabel:
              'خطة ${plan.createdAt == null ? '' : Fmt.dayMonth(plan.createdAt!)}، $status. فتح',
          child: ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  plan.createdAt == null
                      ? 'خطة'
                      : Fmt.dayMonth(plan.createdAt!),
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
                    Fmt.days(plan.durationDays),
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
  const _NewPlanCard({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    return SizedBox(
      width: 140,
      child: InkTile(
        tone: InkTileTone.sunken,
        padding: const EdgeInsetsDirectional.all(InkSpace.s4),
        onTap: () => openNewPlan(context, patientName: name),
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
  const _Notes({required this.plan});

  final Plan plan;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    final notes = [
      if ((plan.generalNotes ?? '').trim().isNotEmpty)
        ('عامة', plan.generalNotes!.trim()),
      if ((plan.fastingNotes ?? '').trim().isNotEmpty)
        ('الصيام', plan.fastingNotes!.trim()),
    ];
    if (notes.isEmpty) {
      return Text(
        'لا ملاحظات في آخر خطة.',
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
                Text(
                  '$label · من خطة ${plan.createdAt == null ? '' : Fmt.dayMonth(plan.createdAt!)}',
                  style: t.captionStrong.copyWith(color: c.inkMuted),
                ),
                const SizedBox(height: InkSpace.s1),
                Text(text, style: t.body),
              ],
            ),
          ),
      ],
    );
  }
}
