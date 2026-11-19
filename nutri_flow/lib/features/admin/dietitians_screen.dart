import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/features/admin/admin_feedback.dart';
import 'package:nutri_flow/features/admin/admin_providers.dart';
import 'package:nutri_flow/features/admin/dietitian_sheets.dart';
import 'package:nutri_flow/features/admin/profile_sheet.dart';
import 'package:nutri_flow/features/admin/standing.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/routing/routes.dart';
import 'package:nutri_flow/services/admin_service.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/profile_card.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// The filter chips, in order. Null shows everyone.
const _filters = <Standing?>[
  null,
  Standing.active,
  Standing.expiring,
  Standing.expired,
  Standing.none,
  Standing.disabled,
];

String _filterLabel(Standing? s, AppLocalizations l10n) => switch (s) {
  null => l10n.labelAll,
  Standing.active => l10n.adminFilterActive,
  Standing.expiring => l10n.adminFilterExpiring,
  Standing.expired => l10n.adminStandingExpired,
  Standing.none => l10n.adminStandingNone,
  Standing.disabled => l10n.adminStandingDisabled,
};

/// Pattern: List / Index, and List–detail on wide screens. Every dietitian
/// with where they stand; search by name or email.
class DietitiansScreen extends ConsumerStatefulWidget {
  const DietitiansScreen({super.key});

  @override
  ConsumerState<DietitiansScreen> createState() => _DietitiansScreenState();
}

class _DietitiansScreenState extends ConsumerState<DietitiansScreen> {
  final _search = TextEditingController();
  Timer? _debounce;

  /// The dietitian open in the detail pane. Kept as a row, not an id: an
  /// action can move them out of the list (another filter, a later page)
  /// and the detail must stay.
  DietitianSummary? _selected;

  @override
  void initState() {
    super.initState();
    _search.text = ref.read(dietitianQueryProvider).search;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(const InkMotion().change, () {
      if (!mounted) return;
      final q = ref.read(dietitianQueryProvider);
      ref.read(dietitianQueryProvider.notifier).state = q.copyWith(
        search: text.trim(),
      );
    });
  }

  /// The search was set from elsewhere (the overview's figures): the
  /// field shows what the list is filtered by, and a search still
  /// waiting to be applied would undo it.
  void _onQuery(DietitianQuery? before, DietitianQuery now) {
    if (before?.search == now.search || _search.text.trim() == now.search) {
      return;
    }
    _debounce?.cancel();
    _search.text = now.search;
  }

  void _create() => unawaited(_createThenSelect());

  Future<void> _createThenSelect() async {
    final created = await showNewDietitianSheet(context);
    if (created != null && mounted) {
      setState(() => _selected = created.summary);
    }
  }

  void _loadMore() => runOrSay(
    ScaffoldMessenger.of(context),
    AppLocalizations.of(context),
    ref.read(dietitiansProvider.notifier).loadMore,
    during: 'load more dietitians',
  );

  void _open(DietitianSummary d, {required bool twoPane}) {
    if (twoPane) {
      setState(() => _selected = d);
      return;
    }
    Navigator.of(
      context,
      rootNavigator: true,
    ).push(inkRoute<void>((_) => DietitianDetailPage(dietitian: d)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    ref.listen(dietitianQueryProvider, _onQuery);
    final query = ref.watch(dietitianQueryProvider);
    final list = ref.watch(dietitiansProvider);
    return LayoutBuilder(
      builder: (context, box) {
        final twoPane = box.maxWidth >= 840;
        final loaded = list.valueOrNull;
        final items = loaded?.items ?? const <DietitianSummary>[];
        final picked = _selected;
        final selected = picked == null
            ? null
            : items.where((d) => d.id == picked.id).firstOrNull ?? picked;
        final listPane = InkRootPage(
          title: l10n.adminTabDietitians,
          eyebrow: loaded == null ? null : '${loaded.total}',
          max: twoPane ? 520 : InkSpace.maxContent,
          onRefresh: () => refreshOrSay(
            context,
            ref.read(dietitiansProvider.notifier).refresh,
          ),
          actions: [
            InkButton(
              label: l10n.adminNewShort,
              icon: InkIcons.userPlus,
              compact: true,
              onPressed: _create,
            ),
          ],
          slivers: [
            SliverInkWidth(
              max: twoPane ? 520 : InkSpace.maxContent,
              sliver: SliverToBoxAdapter(
                child: InkSearchField(
                  controller: _search,
                  hint: l10n.adminDietitianSearchHint,
                  onChanged: _onSearch,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: InkWidth(
                padded: false,
                max: twoPane ? 520 : InkSpace.maxContent,
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    vertical: InkSpace.s4,
                  ),
                  child: InkChipRow(
                    children: [
                      for (final s in _filters)
                        InkChip(
                          label: _filterLabel(s, l10n),
                          selected: query.standing == s,
                          onTap: () =>
                              ref.read(dietitianQueryProvider.notifier).state =
                                  query.copyWith(standing: () => s),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            SliverInkWidth(
              max: twoPane ? 520 : InkSpace.maxContent,
              sliver: switch (list) {
                AsyncError(:final error) when !list.hasValue =>
                  SliverToBoxAdapter(
                    child: InkErrorInline(
                      title: l10n.adminDietitiansLoadFailed,
                      error: error,
                      onRetry: () => ref.invalidate(dietitiansProvider),
                    ),
                  ),
                _ when !list.hasValue => const SliverToBoxAdapter(
                  child: DelayedReveal(child: Skeleton(height: 280)),
                ),
                _
                    when items.isEmpty &&
                        query.search.isEmpty &&
                        query.standing == null =>
                  SliverToBoxAdapter(
                    child: InkEmpty(
                      line: l10n.adminDietitiansEmpty,
                      actionLabel: l10n.adminDietitiansCreateFirst,
                      actionIcon: InkIcons.userPlus,
                      onAction: _create,
                    ),
                  ),
                _ when items.isEmpty => SliverToBoxAdapter(
                  child: InkEmpty(
                    line: query.search.isEmpty
                        ? l10n.adminDietitiansEmptyFilter
                        : l10n.adminNoResults(query.search),
                    actionLabel: l10n.actionShowAll,
                    onAction: () {
                      _search.clear();
                      ref.read(dietitianQueryProvider.notifier).state =
                          const DietitianQuery();
                    },
                  ),
                ),
                _ => SliverList.list(
                  children: [
                    InkGroup(
                      children: [
                        for (final d in items)
                          InkRow(
                            title: d.fullName,
                            subtitle: Format.ltr(d.email),
                            semanticLabel: l10n.joinList([
                              d.fullName,
                              d.standingLine(l10n),
                            ]),
                            trailing: StandingBadge(dietitian: d),
                            onTap: () => _open(d, twoPane: twoPane),
                          ),
                      ],
                    ),
                    if (loaded != null && loaded.hasMore)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          top: InkSpace.s3,
                        ),
                        child: InkButton.secondary(
                          label: l10n.actionShowMore,
                          busy: loaded.loadingMore,
                          onPressed: _loadMore,
                        ),
                      ),
                    const SizedBox(height: InkSpace.navClearance),
                  ],
                ),
              },
            ),
          ],
        );
        if (!twoPane) return listPane;
        return Row(
          children: [
            SizedBox(width: 520, child: listPane),
            VerticalDivider(width: 1, color: context.ink.hairline),
            Expanded(
              child: selected == null
                  ? Center(
                      child: Text(
                        l10n.adminPickDietitian,
                        style: context.type.body.copyWith(
                          color: context.ink.inkMuted,
                        ),
                      ),
                    )
                  : DietitianDetail(
                      key: ValueKey(selected.id),
                      dietitian: selected,
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// The detail as its own page (compact widths).
class DietitianDetailPage extends StatelessWidget {
  const DietitianDetailPage({required this.dietitian, super.key});

  final DietitianSummary dietitian;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const InkTopBar(),
          Expanded(child: DietitianDetail(dietitian: dietitian)),
        ],
      ),
    ),
  );
}

/// One dietitian: account, standing, actions, subscription history.
class DietitianDetail extends ConsumerStatefulWidget {
  const DietitianDetail({required this.dietitian, super.key});

  /// As the list showed them; the detail then follows the server.
  final DietitianSummary dietitian;

  @override
  ConsumerState<DietitianDetail> createState() => _DietitianDetailState();
}

class _DietitianDetailState extends ConsumerState<DietitianDetail> {
  bool _busy = false;

  DietitianKey get _key =>
      (id: widget.dietitian.id, email: widget.dietitian.email);

  /// The dietitian as the server has them now, else as the list had them.
  DietitianSummary get _current =>
      ref.read(dietitianProvider(_key)).valueOrNull ?? widget.dietitian;

  /// Runs an account action; on success reloads the list and says
  /// [success]. Everything it needs is taken before the first await: the
  /// detail may close while the call runs.
  Future<void> _run(
    Future<void> Function(AdminService s) action, {
    required String success,
    required String during,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final service = ref.read(adminServiceProvider);
    final list = ref.read(dietitiansProvider.notifier);
    setState(() => _busy = true);
    try {
      await action(service);
    } on Exception catch (e, s) {
      showAdminFailure(messenger, l10n, e, s, during: during);
      if (mounted) setState(() => _busy = false);
      return;
    }
    final reloaded = await _reload(list);
    showAdminMessage(
      messenger,
      reloaded ? success : l10n.adminDoneListStale(success),
    );
    if (mounted) setState(() => _busy = false);
  }

  /// Reloads the list after a change that worked. A reload that fails
  /// must not read as the change failing: trying again could repeat it.
  static Future<bool> _reload(DietitiansNotifier list) async {
    try {
      await list.refresh();
      return true;
    } on Exception catch (e, s) {
      debugLog('admin: list reload after a change failed: $e\n$s');
      return false;
    }
  }

  void _resetPassword() => unawaited(_confirmAndResetPassword());

  Future<void> _confirmAndResetPassword() async {
    final d = _current;
    // The new password is the only copy: it is shown even if this detail
    // closes while the call runs (another dietitian picked, page left).
    final navContext = Navigator.of(context, rootNavigator: true).context;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final service = ref.read(adminServiceProvider);
    final list = ref.read(dietitiansProvider.notifier);
    final ok = await confirmInk(
      context,
      title: l10n.adminResetPasswordTitle,
      body: l10n.adminResetPasswordBody(d.fullName),
      confirmLabel: l10n.adminResetPasswordConfirm,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final String pw;
    try {
      pw = await service.resetPassword(d.id);
    } on Exception catch (e, s) {
      showAdminFailure(messenger, l10n, e, s, during: 'reset password');
      if (mounted) setState(() => _busy = false);
      return;
    }
    if (navContext.mounted) {
      await showTemporaryPassword(
        navContext,
        name: d.fullName,
        email: d.email,
        password: pw,
      );
    }
    if (!await _reload(list)) {
      showAdminMessage(messenger, l10n.adminListReloadFailed);
    }
    if (mounted) setState(() => _busy = false);
  }

  void _disable() => unawaited(_confirmAndDisable());

  Future<void> _confirmAndDisable() async {
    final d = _current;
    final l10n = AppLocalizations.of(context);
    final ok = await confirmInk(
      context,
      title: l10n.adminDisableTitle(d.fullName),
      body: l10n.adminDisableBody,
      confirmLabel: l10n.adminDisableAction,
    );
    if (!ok || !mounted) return;
    await _run(
      (s) => s.setDisabled(d.id, disabled: true),
      success: l10n.adminDisabled,
      during: 'disable account',
    );
  }

  void _enable() => unawaited(
    _run(
      (s) => s.setDisabled(_current.id, disabled: false),
      success: AppLocalizations.of(context).adminEnabled,
      during: 'enable account',
    ),
  );

  void _activate() => unawaited(_activateAndSay());

  Future<void> _activateAndSay() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final s = await showActivateSheet(context, _current);
    if (s == null) return;
    showAdminMessage(
      messenger,
      l10n.adminActivatedUntil(l10n.dayMonthYear(s.endsAt)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final d =
        ref.watch(dietitianProvider(_key)).valueOrNull ?? widget.dietitian;
    final t = context.type;
    final c = context.ink;
    final history = ref.watch(dietitianHistoryProvider(d.id));
    final now = DateTime.now();
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        InkSpace.gutter,
        InkSpace.s4,
        InkSpace.gutter,
        InkSpace.navClearance,
      ),
      children: [
        Semantics(header: true, child: Text(d.fullName, style: t.title)),
        Text(Format.ltr(d.email), style: t.body.copyWith(color: c.inkMuted)),
        if (d.phone case final phone? when phone.isNotEmpty)
          Text(Format.ltr(phone), style: t.body.copyWith(color: c.inkMuted)),
        const SizedBox(height: InkSpace.s3),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: StandingBadge(dietitian: d),
        ),
        if (d.mustChangePassword) ...[
          const SizedBox(height: InkSpace.s2),
          Text(
            l10n.adminMustChangePassword,
            style: t.caption.copyWith(color: c.inkMuted),
          ),
        ],
        const SizedBox(height: InkSpace.s5),
        Wrap(
          spacing: InkSpace.s2,
          runSpacing: InkSpace.s2,
          children: [
            InkButton(
              label:
                  d.standing == Standing.active ||
                      d.standing == Standing.expiring
                  ? l10n.adminRenew
                  : l10n.adminActivate,
              icon: InkIcons.package,
              compact: true,
              onPressed: _busy || d.disabled ? null : _activate,
            ),
            InkButton.secondary(
              label: l10n.adminResetPasswordAction,
              icon: InkIcons.key,
              compact: true,
              onPressed: _busy ? null : _resetPassword,
            ),
            if (d.disabled)
              InkButton.secondary(
                label: l10n.adminEnableAction,
                icon: InkIcons.retry,
                compact: true,
                busy: _busy,
                onPressed: _enable,
              )
            else
              InkButton(
                label: l10n.adminDisableAction,
                icon: InkIcons.ban,
                kind: InkButtonKind.danger,
                compact: true,
                onPressed: _busy ? null : _disable,
              ),
          ],
        ),
        InkSectionHeader(l10n.adminProfileSection),
        _ProfileSection(dietitian: d),
        InkSectionHeader(l10n.adminHistorySection),
        switch (history) {
          AsyncError(:final error) when !history.hasValue => InkErrorInline(
            title: l10n.adminHistoryLoadFailed,
            error: error,
            onRetry: () => ref.invalidate(dietitianHistoryProvider(d.id)),
          ),
          _ when !history.hasValue => const Skeleton(height: 120),
          AsyncData(:final value) when value.isEmpty => InkEmpty(
            line: l10n.adminHistoryEmpty,
          ),
          _ => InkGroup(
            children: [
              for (final s in history.requireValue)
                InkRow(
                  leading: InkIcon(
                    s.runningAt(now)
                        ? InkIcons.success
                        : s.upcomingAt(now)
                        ? InkIcons.hourglass
                        : InkIcons.calendar,
                    color: s.runningAt(now) ? c.primary : c.inkMuted,
                  ),
                  title: [
                    s.packageName ?? '—',
                    if (s.runningAt(now)) l10n.adminPeriodRunning,
                    if (s.upcomingAt(now)) l10n.adminPeriodUpcoming,
                  ].join(' · '),
                  subtitle: l10n.subscriptionPeriod(
                    l10n.dayMonthYear(s.startsAt),
                    l10n.dayMonthYear(s.endsAt),
                  ),
                  trailing: switch (s.price) {
                    null => null,
                    final price => Text(
                      Format.ltr(
                        '${Format.num(price, places: 2)} ${s.currency ?? ''}',
                      ),
                      style: t.caption,
                    ),
                  },
                ),
            ],
          ),
        },
      ],
    );
  }
}

/// The dietitian's clinic profile as the PDF prints it, and Edit (only the
/// admin can change it). A failed load is said with a retry.
class _ProfileSection extends ConsumerWidget {
  const _ProfileSection({required this.dietitian});

  final DietitianSummary dietitian;

  /// For the Edit button: the sheet says its own failures; a save is said
  /// here once the sheet has closed.
  static void _edit(
    BuildContext context,
    DietitianSummary d,
    DietitianProfile? profile,
  ) => unawaited(_editAndSay(context, d, profile));

  static Future<void> _editAndSay(
    BuildContext context,
    DietitianSummary d,
    DietitianProfile? profile,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final saved = await showEditProfileSheet(
      context,
      dietitian: d,
      profile: profile,
    );
    if (saved != null) showAdminMessage(messenger, l10n.widgetsProfileSaved);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final profile = ref.watch(dietitianProfileAdminProvider(dietitian.id));
    return switch (profile) {
      AsyncError(:final error) when !profile.hasValue => InkErrorInline(
        title: l10n.widgetsProfileLoadFailed,
        error: error,
        onRetry: () =>
            ref.invalidate(dietitianProfileAdminProvider(dietitian.id)),
      ),
      _ when !profile.hasValue => const InkTile(child: ProfileCardSkeleton()),
      _ => InkTile(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ProfileCard(profile: profile.valueOrNull),
            const SizedBox(height: InkSpace.s2),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: InkButton.secondary(
                label: l10n.adminProfileEdit,
                icon: InkIcons.edit,
                compact: true,
                onPressed: () => _edit(context, dietitian, profile.valueOrNull),
              ),
            ),
          ],
        ),
      ),
    };
  }
}
