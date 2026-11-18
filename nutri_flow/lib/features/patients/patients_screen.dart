import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/text/fold.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/data/repositories/patient_list_entry.dart';
import 'package:nutri_flow/features/patients/patient_profile_screen.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/routing/routes.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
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

  /// The query this filter asks the server for, with [search].
  PatientPageQuery query(String search) => switch (this) {
    _Filter.all => PatientPageQuery(search: search),
    _Filter.running => PatientPageQuery(search: search, runningOnly: true),
    _Filter.lose => PatientPageQuery(search: search, goal: PatientGoal.lose),
    _Filter.maintain => PatientPageQuery(
      search: search,
      goal: PatientGoal.maintain,
    ),
    _Filter.gain => PatientPageQuery(search: search, goal: PatientGoal.gain),
  };

  static _Filter of(PatientPageQuery q) {
    if (q.runningOnly) return _Filter.running;
    return switch (q.goal) {
      PatientGoal.lose => _Filter.lose,
      PatientGoal.maintain => _Filter.maintain,
      PatientGoal.gain => _Filter.gain,
      _ => _Filter.all,
    };
  }
}

/// Arabic letters in dictionary order, for grouping and the scrubber.
const _alphabet = [
  'ا', 'ب', 'ت', 'ث', 'ج', 'ح', 'خ', 'د', 'ذ', 'ر', 'ز', 'س', 'ش', 'ص', //
  'ض', 'ط', 'ظ', 'ع', 'غ', 'ف', 'ق', 'ك', 'ل', 'م', 'ن', 'ه', 'و', 'ي',
];

String _letterOf(PatientListEntry p) {
  final i = Fold.of(Format.initial(p.record.fullName));
  return _alphabet.contains(i) ? i : '#';
}

int _letterRank(String l) {
  final i = _alphabet.indexOf(l);
  return i < 0 ? 999 : i;
}

/// How far from the end of the list a scroll starts loading the next page.
const _loadAhead = 600.0;

/// Pattern: List / Index. The patients, a server page at a time, with
/// search and filters asked of the server, letter sections and a scrubber
/// along the edge.
class PatientsScreen extends ConsumerStatefulWidget {
  const PatientsScreen({super.key});

  @override
  ConsumerState<PatientsScreen> createState() => _PatientsScreenState();
}

class _PatientsScreenState extends ConsumerState<PatientsScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  final _sectionKeys = <String, GlobalKey>{};

  /// A page loaded by scrolling failed: scrolling stops asking (it would
  /// fail again on every move) until "show more" is tapped or the query
  /// changes.
  bool _autoLoadFailed = false;

  @override
  void initState() {
    super.initState();
    _search.text = ref.read(patientPageQueryProvider).search;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _setQuery(PatientPageQuery query) {
    _autoLoadFailed = false;
    ref.read(patientPageQueryProvider.notifier).state = query;
  }

  /// The search goes to the server once typing pauses.
  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(const InkMotion().change, () {
      if (!mounted) return;
      _setQuery(
        ref.read(patientPageQueryProvider).copyWith(search: text.trim()),
      );
    });
  }

  void _showAll() {
    _debounce?.cancel();
    _search.clear();
    _setQuery(const PatientPageQuery());
  }

  void _retry() => ref
    ..invalidate(patientPageProvider)
    ..invalidate(recentPatientsProvider);

  /// Pull to refresh: the rows shown stay while it loads; a failure is
  /// said above them (the list carries the error).
  Future<void> _refresh() async {
    ref.invalidate(recentPatientsProvider);
    try {
      await ref.read(patientPageProvider.notifier).refresh();
    } on Exception catch (e, s) {
      debugLog('patients: refresh failed: $e\n$s');
    }
  }

  /// The next page. A failure is said; one met while scrolling also stops
  /// scrolling from asking again.
  void _loadMore({bool auto = false}) {
    if (auto && _autoLoadFailed) return;
    _autoLoadFailed = false;
    launchInk(context, _nextPage, failure: 'تعذّر تحميل المزيد.');
  }

  Future<void> _nextPage() async {
    try {
      await ref.read(patientPageProvider.notifier).loadMore();
    } on Exception {
      _autoLoadFailed = true;
      rethrow;
    }
  }

  bool _onScroll(ScrollUpdateNotification n) {
    if (n.depth == 0 &&
        n.metrics.axis == Axis.vertical &&
        n.metrics.extentAfter < _loadAhead) {
      final loaded = ref.read(patientPageProvider).valueOrNull;
      if (loaded != null && loaded.hasMore && !loaded.loadingMore) {
        _loadMore(auto: true);
      }
    }
    return false;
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
    final l10n = AppLocalizations.of(context);
    final query = ref.watch(patientPageQueryProvider);
    final filter = _Filter.of(query);
    final list = ref.watch(patientPageProvider);
    final everyone = ref.watch(recentPatientsProvider).valueOrNull?.total;
    // A failed refresh keeps the loaded rows and carries its error.
    final refreshError = list.hasValue && !list.isLoading ? list.error : null;
    final loaded = list.valueOrNull;
    final items = loaded?.items ?? const <PatientListEntry>[];
    // Rows come by folded name from the server; sections follow the
    // alphabet, a name in another script last.
    final groups = <String, List<PatientListEntry>>{};
    for (final p in items) {
      groups.putIfAbsent(_letterOf(p), () => []).add(p);
    }
    final letters = groups.keys.toList()
      ..sort((a, b) => _letterRank(a).compareTo(_letterRank(b)));

    return Stack(
      children: [
        NotificationListener<ScrollUpdateNotification>(
          onNotification: _onScroll,
          child: InkRootPage(
            title: 'المرضى',
            eyebrow: everyone == null ? null : l10n.patients(everyone),
            onRefresh: _refresh,
            slivers: [
              SliverInkWidth(
                sliver: SliverToBoxAdapter(
                  child: InkSearchField(
                    controller: _search,
                    hint: 'ابحث باسم المريض',
                    onChanged: _onSearch,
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
                            selected: filter == f,
                            // Only the list shown is counted (on the
                            // server); the others would each cost a query.
                            count: filter == f && loaded != null
                                ? loaded.total
                                : null,
                            onTap: () => _setQuery(f.query(query.search)),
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
                sliver: switch (list) {
                  AsyncError(:final error) when !list.hasValue =>
                    SliverToBoxAdapter(
                      child: InkErrorInline(
                        title: 'تعذّر تحميل المرضى',
                        error: error,
                        onRetry: _retry,
                      ),
                    ),
                  // First load, or a new query over an empty answer.
                  _ when !list.hasValue || (items.isEmpty && list.isLoading) =>
                    const SliverToBoxAdapter(
                      child: DelayedReveal(child: _ListSkeleton()),
                    ),
                  _ when items.isEmpty && query.isEverything =>
                    SliverToBoxAdapter(
                      child: InkEmpty(
                        line: 'لا مرضى بعد.',
                        actionLabel: 'أضف أول مريض',
                        onAction: () => openNewPatient(context),
                      ),
                    ),
                  _ when items.isEmpty => SliverToBoxAdapter(
                    child: InkEmpty(
                      line: query.search.isEmpty
                          ? 'لا مرضى في «${filter.label}».'
                          : 'لا نتائج لـ «${query.search}».',
                      actionLabel: 'عرض الكل',
                      onAction: _showAll,
                    ),
                  ),
                  _ => SliverList.list(
                    children: [
                      for (final letter in letters) ...[
                        Padding(
                          key: _sectionKeys.putIfAbsent(letter, GlobalKey.new),
                          padding: const EdgeInsetsDirectional.only(
                            top: InkSpace.s4,
                            bottom: InkSpace.s2,
                            start: InkSpace.s2,
                          ),
                          child: Semantics(
                            header: true,
                            child: Text(
                              letter,
                              style: context.type.section.copyWith(
                                color: context.ink.inkMuted,
                              ),
                            ),
                          ),
                        ),
                        _Group(patients: groups[letter]!),
                      ],
                      if (loaded != null && loaded.hasMore)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            top: InkSpace.s4,
                          ),
                          child: InkButton.secondary(
                            label: 'عرض المزيد',
                            busy: loaded.loadingMore,
                            onPressed: _loadMore,
                          ),
                        ),
                      // Room for the scrubber's last letter above the nav.
                      const SizedBox(height: InkSpace.s8),
                    ],
                  ),
                },
              ),
            ],
          ),
        ),
        if (letters.length > 4 && !largeText(context))
          PositionedDirectional(
            end: 2,
            top: MediaQuery.paddingOf(context).top + 180,
            bottom: InkSpace.navClearance + InkSpace.s4,
            child: _Scrubber(letters: letters, onLetter: _jump),
          ),
      ],
    );
  }
}

/// One letter's patients in a single framed card, hairlines between rows.
class _Group extends StatelessWidget {
  const _Group({required this.patients});

  final List<PatientListEntry> patients;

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

  final PatientListEntry patient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final t = context.type;
    final name = patient.record.fullName;
    final until = patient.runningUntil;
    final running = until != null && patient.hasRunningPlan();
    final last = patient.lastPlanAt?.toLocal();
    final meta = [
      if (patient.planCount == 0)
        'لا خطط بعد'
      else
        l10n.plans(patient.planCount),
      if (last != null) 'آخر خطة ${l10n.dayMonth(last)}',
    ].join(' · ');
    final status = running
        ? 'خطة جارية حتى ${l10n.dayMonth(until)}'
        : 'لا خطة جارية';
    final goal = patient.record.goal?.label(l10n);
    return Semantics(
      button: true,
      label: '$name. ${goal == null ? '' : '$goal. '}$meta. $status',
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
              InkAvatar(name: name),
              const SizedBox(width: InkSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: t.bodyStrong),
                    if (goal != null)
                      Text(goal, style: t.captionStrong.copyWith(color: c.ink)),
                    Text(meta, style: t.caption.copyWith(color: c.inkMuted)),
                    // The patient's "tag": where they stand now, in words.
                    Text(
                      status,
                      style: t.captionStrong.copyWith(
                        color: running ? c.ink : c.inkMuted,
                      ),
                    ),
                  ],
                ),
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
