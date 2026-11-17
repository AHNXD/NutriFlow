import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/models/plan_timing.dart';
import 'package:nutri_flow/core/text/fold.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/data/providers/patient_entries.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/patients/patient_profile_screen.dart';
import 'package:nutri_flow/routing/routes.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/charts/ring.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/figures.dart';
import 'package:nutri_flow/widgets/ink_open.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/states.dart';

enum _Filter {
  all('الكل'),
  running('خطة جارية'),
  lose('نزول الوزن'),
  maintain('ثبات الوزن'),
  gain('زيادة الوزن');

  const _Filter(this.label);
  final String label;

  bool test(PatientEntry p) => switch (this) {
    _Filter.all => true,
    _Filter.running => p.hasRunningPlan,
    _Filter.lose => p.record.goal == PatientGoal.lose,
    _Filter.maintain => p.record.goal == PatientGoal.maintain,
    _Filter.gain => p.record.goal == PatientGoal.gain,
  };
}

/// Arabic letters in dictionary order, for grouping and the scrubber.
const _alphabet = [
  'ا', 'ب', 'ت', 'ث', 'ج', 'ح', 'خ', 'د', 'ذ', 'ر', 'ز', 'س', 'ش', 'ص', //
  'ض', 'ط', 'ظ', 'ع', 'غ', 'ف', 'ق', 'ك', 'ل', 'م', 'ن', 'ه', 'و', 'ي',
];

String _letterOf(PatientEntry p) {
  final i = Fold.of(Format.initial(p.name));
  return _alphabet.contains(i) ? i : '#';
}

int _letterRank(String l) {
  final i = _alphabet.indexOf(l);
  return i < 0 ? 999 : i;
}

/// Pattern: List / Index. Every patient (grouped from their plans), with
/// search, filters, letter sections and a scrubber along the edge.
class PatientsScreen extends ConsumerStatefulWidget {
  const PatientsScreen({super.key});

  @override
  ConsumerState<PatientsScreen> createState() => _PatientsScreenState();
}

class _PatientsScreenState extends ConsumerState<PatientsScreen> {
  final _search = TextEditingController();
  _Filter _filter = _Filter.all;
  final _sectionKeys = <String, GlobalKey>{};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _retry() {
    ref
      ..invalidate(patientListProvider)
      ..invalidate(planListProvider);
  }

  void _jump(String letter) {
    final ctx = _sectionKeys[letter]?.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: context.motionFor(context.motion.quick),
    );
  }

  @override
  Widget build(BuildContext context) {
    final patients = ref.watch(patientsProvider);
    // A failed refresh keeps the loaded list; patientsProvider drops such
    // an error, so it is read from the two lists it joins.
    final listError =
        ref.watch(patientListProvider).error ??
        ref.watch(planListProvider).error;
    final refreshError = patients.hasValue ? listError : null;
    final all = patients.valueOrNull ?? const <PatientEntry>[];
    final shown =
        [
          for (final p in all)
            if (_filter.test(p) && Fold.matches(p.name, _search.text)) p,
        ]..sort((a, b) {
          final r = _letterRank(
            _letterOf(a),
          ).compareTo(_letterRank(_letterOf(b)));
          return r != 0 ? r : Fold.of(a.name).compareTo(Fold.of(b.name));
        });
    final groups = <String, List<PatientEntry>>{};
    for (final p in shown) {
      groups.putIfAbsent(_letterOf(p), () => []).add(p);
    }

    return Stack(
      children: [
        InkRootPage(
          title: 'المرضى',
          eyebrow: patients.hasValue ? Format.patients(all.length) : null,
          onRefresh: () async {
            await Future.wait([
              ref.read(patientListProvider.notifier).refresh(),
              ref.read(planListProvider.notifier).refresh(),
            ]);
          },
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
            SliverToBoxAdapter(
              child: InkWidth(
                padded: false,
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    vertical: InkSpace.s4,
                  ),
                  child: InkChipRow(
                    children: [
                      for (final f in _Filter.values)
                        InkChip(
                          label: f.label,
                          selected: _filter == f,
                          count: patients.hasValue
                              ? all.where(f.test).length
                              : null,
                          onTap: () => setState(() => _filter = f),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (refreshError != null)
              SliverInkWidth(
                sliver: SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      bottom: InkSpace.s4,
                    ),
                    child: InkErrorInline(
                      title: 'تعذّر تحديث المرضى',
                      error: refreshError,
                      onRetry: _retry,
                    ),
                  ),
                ),
              ),
            SliverInkWidth(
              sliver: switch (patients) {
                AsyncError(:final error) when !patients.hasValue =>
                  SliverToBoxAdapter(
                    child: InkErrorInline(
                      title: 'تعذّر تحميل المرضى',
                      error: error,
                      onRetry: _retry,
                    ),
                  ),
                _ when !patients.hasValue => const SliverToBoxAdapter(
                  child: DelayedReveal(child: _ListSkeleton()),
                ),
                _ when all.isEmpty => SliverToBoxAdapter(
                  child: InkEmpty(
                    line: 'لا مرضى بعد.',
                    actionLabel: 'أضف أول مريض',
                    onAction: () => openNewPatient(context),
                  ),
                ),
                _ when shown.isEmpty => SliverToBoxAdapter(
                  child: InkEmpty(
                    line: _search.text.trim().isEmpty
                        ? 'لا مرضى في «${_filter.label}».'
                        : 'لا نتائج لـ «${_search.text.trim()}».',
                    actionLabel: 'عرض الكل',
                    onAction: () => setState(() {
                      _search.clear();
                      _filter = _Filter.all;
                    }),
                  ),
                ),
                _ => SliverList.list(
                  children: [
                    for (final e in groups.entries) ...[
                      Padding(
                        key: _sectionKeys.putIfAbsent(e.key, GlobalKey.new),
                        padding: const EdgeInsetsDirectional.only(
                          top: InkSpace.s4,
                          bottom: InkSpace.s2,
                          start: InkSpace.s2,
                        ),
                        child: Semantics(
                          header: true,
                          child: Text(
                            e.key,
                            style: context.type.section.copyWith(
                              color: context.ink.inkMuted,
                            ),
                          ),
                        ),
                      ),
                      _Group(patients: e.value),
                    ],
                    // Room for the scrubber's last letter above the nav.
                    const SizedBox(height: InkSpace.s8),
                  ],
                ),
              },
            ),
          ],
        ),
        if (groups.length > 4 && !largeText(context))
          PositionedDirectional(
            end: 2,
            top: MediaQuery.paddingOf(context).top + 180,
            bottom: InkSpace.navClearance + InkSpace.s4,
            child: _Scrubber(letters: groups.keys.toList(), onLetter: _jump),
          ),
      ],
    );
  }
}

/// One letter's patients in a single framed card, hairlines between rows.
class _Group extends StatelessWidget {
  const _Group({required this.patients});

  final List<PatientEntry> patients;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: InkSpace.cardRadius,
      ),
      child: Column(
        children: [
          for (final (i, p) in patients.indexed) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 72),
                child: Divider(color: c.hairline),
              ),
            InkOpen(
              radius: i == 0 && patients.length == 1
                  ? InkSpace.cardRadius
                  : BorderRadius.vertical(
                      top: i == 0 ? InkSpace.card : Radius.zero,
                      bottom: i == patients.length - 1
                          ? InkSpace.card
                          : Radius.zero,
                    ),
              closed: (context, open) => _PatientRow(patient: p, onTap: open),
              open: (_) => PatientProfileScreen(patientId: p.id),
            ),
          ],
        ],
      ),
    );
  }
}

class _PatientRow extends StatelessWidget {
  const _PatientRow({required this.patient, required this.onTap});

  final PatientEntry patient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final running = patient.plans
        .map((p) => (p, PlanTiming.of(p)))
        .where((x) => x.$2.isRunning)
        .firstOrNull;
    final last = patient.lastSeen;
    final meta = [
      if (patient.plans.isEmpty)
        'لا خطط بعد'
      else
        Format.plans(patient.plans.length),
      if (last != null) 'آخر خطة ${Format.dayMonth(last)}',
    ].join(' · ');
    final status = running == null
        ? 'لا خطة جارية'
        : 'يوم ${running.$2.dayIndex} من ${running.$2.total}';
    final goal = patient.record.goal?.labelAr;
    return Semantics(
      button: true,
      label: '${patient.name}. ${goal == null ? '' : '$goal. '}$meta. $status',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: InkSpace.s4,
            vertical: InkSpace.s3,
          ),
          child: Row(
            children: [
              InkAvatar(name: patient.name),
              const SizedBox(width: InkSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(patient.name, style: t.bodyStrong),
                    if (goal != null)
                      Text(goal, style: t.captionStrong.copyWith(color: c.ink)),
                    Text(meta, style: t.caption.copyWith(color: c.inkMuted)),
                    // The patient's "tag": where they stand now, in words.
                    Text(
                      status,
                      style: t.captionStrong.copyWith(
                        color: running == null ? c.inkMuted : c.ink,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: InkSpace.s3),
              // Mini ring: progress through the running plan. Absent when
              // nothing is running, rather than drawn empty.
              if (running != null)
                InkRing(
                  size: 40,
                  semanticLabel: status,
                  scene: RingScene(
                    segments: [RingSegment(running.$2.fraction, c.progress)],
                    track: c.sunken,
                    stroke: 5,
                  ),
                  child: Text('${running.$2.dayIndex}', style: t.numberSmall),
                ),
              const SizedBox(width: InkSpace.s4),
            ],
          ),
        ),
      ),
    );
  }
}

/// Letters along the end edge; tap or drag to jump to a section. A pure
/// translator: pointer → letter index → the parent's jump.
class _Scrubber extends StatelessWidget {
  const _Scrubber({required this.letters, required this.onLetter});

  final List<String> letters;
  final ValueChanged<String> onLetter;

  void _at(double y, double height) {
    if (letters.isEmpty || height <= 0) return;
    final i = (y / height * letters.length).floor().clamp(
      0,
      letters.length - 1,
    );
    onLetter(letters[i]);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    return Semantics(
      label: 'فهرس الحروف',
      container: true,
      child: LayoutBuilder(
        builder: (context, box) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragStart: (d) => _at(d.localPosition.dy, box.maxHeight),
          onVerticalDragUpdate: (d) => _at(d.localPosition.dy, box.maxHeight),
          onTapDown: (d) => _at(d.localPosition.dy, box.maxHeight),
          child: SizedBox(
            width: 24,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final l in letters)
                  Semantics(
                    button: true,
                    label: 'الانتقال إلى $l',
                    onTap: () => onLetter(l),
                    child: Text(
                      l,
                      style: t.captionStrong.copyWith(color: c.inkMuted),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ListSkeleton extends StatelessWidget {
  const _ListSkeleton();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.ink.surface,
        borderRadius: InkSpace.cardRadius,
      ),
      child: Column(
        children: [
          for (var i = 0; i < 5; i++)
            const Padding(
              padding: EdgeInsetsDirectional.all(InkSpace.s4),
              child: Row(
                children: [
                  Skeleton(width: 44, height: 44, radius: InkSpace.pillRadius),
                  SizedBox(width: InkSpace.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Skeleton(width: 140),
                        SizedBox(height: InkSpace.s2),
                        Skeleton(width: 90, height: 12),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
