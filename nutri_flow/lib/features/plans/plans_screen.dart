import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_timing.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/routing/routes.dart';
import 'package:nutri_flow/services/debug_log.dart';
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

/// How far from the end of the list a scroll starts loading the next page.
const _loadAhead = 600.0;

/// Pattern: List / Index. Plans by where they stand: running now (large,
/// with their progress and a direct PDF action), then the rest as compact
/// rows. Newest first within each. Loaded a server page at a time; the
/// search is asked of the server, so it finds plans not loaded yet.
class PlansScreen extends ConsumerStatefulWidget {
  const PlansScreen({super.key});

  @override
  ConsumerState<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends ConsumerState<PlansScreen> {
  final _search = TextEditingController();
  Timer? _debounce;

  /// A page loaded by scrolling failed: scrolling stops asking (it would
  /// fail again on every move) until "show more" is tapped or the search
  /// changes.
  bool _autoLoadFailed = false;

  @override
  void initState() {
    super.initState();
    _search.text = ref.read(planPageQueryProvider);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _setSearch(String text) {
    _autoLoadFailed = false;
    ref.read(planPageQueryProvider.notifier).state = text;
  }

  /// The search goes to the server once typing pauses.
  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(const InkMotion().change, () {
      if (mounted) _setSearch(text.trim());
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _search.clear();
    _setSearch('');
  }

  /// Pull to refresh: the rows shown stay while it loads; a failure is
  /// said above them (the list carries the error).
  Future<void> _refresh() async {
    try {
      await ref.read(planPageProvider.notifier).refresh();
    } on Exception catch (e, s) {
      debugLog('plans: refresh failed: $e\n$s');
    }
  }

  /// The next page. A failure is said; one met while scrolling also stops
  /// scrolling from asking again.
  void _loadMore({bool auto = false}) {
    if (auto && _autoLoadFailed) return;
    _autoLoadFailed = false;
    launchInk(
      context,
      _nextPage,
      failure: AppLocalizations.of(context).plansLoadMoreFailed,
    );
  }

  Future<void> _nextPage() async {
    try {
      await ref.read(planPageProvider.notifier).loadMore();
    } on Exception {
      _autoLoadFailed = true;
      rethrow;
    }
  }

  bool _onScroll(ScrollUpdateNotification n) {
    if (n.depth == 0 &&
        n.metrics.axis == Axis.vertical &&
        n.metrics.extentAfter < _loadAhead) {
      final loaded = ref.read(planPageProvider).valueOrNull;
      if (loaded != null && loaded.hasMore && !loaded.loadingMore) {
        _loadMore(auto: true);
      }
    }
    return false;
  }

  Future<void> _delete(Plan plan) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmInk(
      context,
      title: l10n.plansDeleteTitle(plan.patientName),
      body: l10n.plansDeleteBody,
      confirmLabel: l10n.plansDeletePlan,
    );
    if (!ok || !mounted) return;
    await runInk(
      context,
      () => ref.read(planWriterProvider).delete(plan.id),
      success: l10n.plansDeleted(plan.patientName),
      failure: l10n.failedDelete,
    );
  }

  void _menu(Plan plan) => unawaited(
    showInkSheet<void>(context, builder: (sheet) => _menuSheet(sheet, plan)),
  );

  Widget _menuSheet(BuildContext sheet, Plan plan) {
    final l10n = AppLocalizations.of(sheet);
    return InkSheetScaffold(
      title: plan.patientName,
      children: [
        InkGroup(
          children: [
            InkRow(
              leading: const InkIcon(InkIcons.plans),
              title: l10n.plansOpenPlan,
              onTap: () {
                Navigator.of(sheet).pop();
                unawaited(openPlan(context, plan.id));
              },
            ),
            InkRow(
              leading: const InkIcon(InkIcons.file),
              title: l10n.plansPreviewPdf,
              onTap: () {
                Navigator.of(sheet).pop();
                unawaited(openPdf(context, plan.id));
              },
            ),
            InkRow(
              leading: InkIcon(InkIcons.trash, color: context.ink.dangerText),
              title: l10n.plansDeletePlan,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final search = ref.watch(planPageQueryProvider);
    final plans = ref.watch(planPageProvider);
    // A failed refresh keeps the loaded list (the error carries it), so the
    // failure is shown above the list rather than lost behind it.
    final refreshError = plans.hasValue && !plans.isLoading
        ? plans.error
        : null;
    final loaded = plans.valueOrNull;
    final hits = loaded?.items ?? const <Plan>[];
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

    return NotificationListener<ScrollUpdateNotification>(
      onNotification: _onScroll,
      child: InkRootPage(
        title: l10n.navPlans,
        eyebrow: loaded != null && search.isEmpty
            ? l10n.plans(loaded.total)
            : null,
        onRefresh: _refresh,
        slivers: [
          SliverInkWidth(
            sliver: SliverToBoxAdapter(
              child: InkSearchField(
                controller: _search,
                hint: l10n.plansSearchHint,
                onChanged: _onSearch,
              ),
            ),
          ),
          if (refreshError != null)
            SliverInkWidth(
              sliver: SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(top: InkSpace.s4),
                  child: InkErrorInline(
                    title: l10n.plansRefreshFailed,
                    error: refreshError,
                    onRetry: () => ref.invalidate(planPageProvider),
                  ),
                ),
              ),
            ),
          SliverInkWidth(
            sliver: switch (plans) {
              AsyncError(:final error) when !plans.hasValue =>
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(top: InkSpace.s5),
                    child: InkErrorInline(
                      title: l10n.plansLoadFailed,
                      error: error,
                      onRetry: () => ref.invalidate(planPageProvider),
                    ),
                  ),
                ),
              // First load, or a new search over an empty answer.
              _ when !plans.hasValue || (hits.isEmpty && plans.isLoading) =>
                const SliverToBoxAdapter(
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
              _ when hits.isEmpty && search.isEmpty => SliverToBoxAdapter(
                child: InkEmpty(
                  line: l10n.plansEmpty,
                  actionLabel: l10n.plansCreateFirst,
                  onAction: () =>
                      unawaited(openNewPlan(context, newPatient: true)),
                ),
              ),
              _ when hits.isEmpty => SliverToBoxAdapter(
                child: InkEmpty(
                  line: l10n.plansNoResults(search),
                  actionLabel: l10n.actionClearSearch,
                  actionIcon: InkIcons.close,
                  onAction: _clearSearch,
                ),
              ),
              _ => SliverList.list(
                children: [
                  if (running.isNotEmpty) ...[
                    InkSectionHeader(
                      l10n.plansRunningNow,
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
                    InkSectionHeader(l10n.plansNotRunning, top: InkSpace.s6),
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
                  if (loaded != null && loaded.hasMore)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        top: InkSpace.s4,
                      ),
                      child: InkButton.secondary(
                        label: l10n.actionShowMore,
                        busy: loaded.loadingMore,
                        onPressed: _loadMore,
                      ),
                    ),
                ],
              ),
            },
          ),
        ],
      ),
    );
  }
}

class _RunningCard extends StatelessWidget {
  const _RunningCard({required this.plan, required this.onMenu});

  final Plan plan;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
                label: l10n.plansRunningSemantic(
                  plan.patientName,
                  timing.dayIndex ?? 0,
                  timing.total,
                ),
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
                          l10n.plansDayWord,
                          style: t.caption.copyWith(color: c.inkMuted),
                        ),
                        const SizedBox(width: InkSpace.s1),
                        Text('${timing.dayIndex}', style: t.title),
                        const SizedBox(width: InkSpace.s1),
                        Text(
                          l10n.plansOfTotal(timing.total),
                          style: t.caption.copyWith(color: c.inkMuted),
                        ),
                        if (plan.fastingHours != null) ...[
                          const SizedBox(width: InkSpace.s3),
                          Flexible(
                            child: Text(
                              '· ${l10n.plansFastingHours(plan.fastingHours!)}',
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
                  tooltip: l10n.plansPdfTooltip(plan.patientName),
                  filled: true,
                  onPressed: () => unawaited(openPdf(context, plan.id)),
                ),
                InkIconButton(
                  icon: InkIcons.more,
                  tooltip: l10n.plansOptionsTooltip(plan.patientName),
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
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final timing = PlanTiming.of(plan);
    final meta = [
      l10n.days(plan.durationDays),
      if (plan.fastingHours case final hours?) l10n.plansFastingHours(hours),
      if (plan.createdAt != null) l10n.dayMonth(plan.createdAt!),
    ].join(' · ');
    return InkOpen(
      closed: (context, open) => Semantics(
        button: true,
        label:
            '${plan.patientName}. $meta. '
            '${timing.isFinished ? l10n.plansFinished : ''}',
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
                            l10n.plansFinished,
                            style: t.captionStrong.copyWith(color: c.inkMuted),
                          ),
                      ],
                    ),
                  ),
                ),
                InkIconButton(
                  icon: InkIcons.more,
                  tooltip: l10n.plansOptionsTooltip(plan.patientName),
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
