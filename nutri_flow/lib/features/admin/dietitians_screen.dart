import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/features/admin/admin_feedback.dart';
import 'package:nutri_flow/features/admin/admin_providers.dart';
import 'package:nutri_flow/features/admin/dietitian_sheets.dart';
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
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

const _filters = <(Standing?, String)>[
  (null, 'الكل'),
  (Standing.active, 'فعّال'),
  (Standing.expiring, 'ينتهي قريبًا'),
  (Standing.expired, 'منتهٍ'),
  (Standing.none, 'بلا اشتراك'),
  (Standing.disabled, 'موقوف'),
];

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
          title: 'الأخصائيون',
          eyebrow: loaded == null ? null : '${loaded.total}',
          max: twoPane ? 520 : InkSpace.maxContent,
          onRefresh: () => refreshOrSay(
            context,
            ref.read(dietitiansProvider.notifier).refresh,
          ),
          actions: [
            InkButton(
              label: 'جديد',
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
                  hint: 'ابحث بالاسم أو البريد',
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
                      for (final (s, label) in _filters)
                        InkChip(
                          label: label,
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
                      title: 'تعذّر تحميل الأخصائيين',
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
                      line: 'لا أخصائيين بعد.',
                      actionLabel: 'أنشئ أول حساب',
                      actionIcon: InkIcons.userPlus,
                      onAction: _create,
                    ),
                  ),
                _ when items.isEmpty => SliverToBoxAdapter(
                  child: InkEmpty(
                    line: query.search.isEmpty
                        ? 'لا أحد في هذا التصنيف.'
                        : 'لا نتائج لـ «${query.search}».',
                    actionLabel: 'عرض الكل',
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
                            semanticLabel: '${d.fullName}، ${d.standingLine}',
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
                          label: 'عرض المزيد',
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
                        'اختر أخصائيًا لعرض حسابه واشتراكاته.',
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
    final service = ref.read(adminServiceProvider);
    final list = ref.read(dietitiansProvider.notifier);
    setState(() => _busy = true);
    try {
      await action(service);
    } on Exception catch (e, s) {
      showAdminFailure(messenger, e, s, during: during);
      if (mounted) setState(() => _busy = false);
      return;
    }
    final reloaded = await _reload(list);
    showAdminMessage(
      messenger,
      reloaded ? success : '$success تعذّر تحديث القائمة؛ اسحبها للتحديث.',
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
    final service = ref.read(adminServiceProvider);
    final list = ref.read(dietitiansProvider.notifier);
    final ok = await confirmInk(
      context,
      title: 'إعادة تعيين كلمة المرور؟',
      body:
          'تتوقف كلمة مرور ${d.fullName} الحالية فورًا، ويدخل بكلمة مؤقتة '
          'جديدة تظهر لك مرة واحدة.',
      confirmLabel: 'إعادة التعيين',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final String pw;
    try {
      pw = await service.resetPassword(d.id);
    } on Exception catch (e, s) {
      showAdminFailure(messenger, e, s, during: 'reset password');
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
      showAdminMessage(messenger, 'تعذّر تحديث القائمة؛ اسحبها للتحديث.');
    }
    if (mounted) setState(() => _busy = false);
  }

  void _disable() => unawaited(_confirmAndDisable());

  Future<void> _confirmAndDisable() async {
    final d = _current;
    final ok = await confirmInk(
      context,
      title: 'إيقاف حساب ${d.fullName}؟',
      body:
          'يُسجَّل خروجه من كل الأجهزة ولا يستطيع الدخول حتى تعيد تفعيله. '
          'بياناته واشتراكه يبقيان كما هما.',
      confirmLabel: 'إيقاف الحساب',
    );
    if (!ok || !mounted) return;
    await _run(
      (s) => s.setDisabled(d.id, disabled: true),
      success: 'أُوقف الحساب.',
      during: 'disable account',
    );
  }

  void _enable() => unawaited(
    _run(
      (s) => s.setDisabled(_current.id, disabled: false),
      success: 'أُعيد تفعيل الحساب.',
      during: 'enable account',
    ),
  );

  void _activate() => unawaited(_activateAndSay());

  Future<void> _activateAndSay() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final s = await showActivateSheet(context, _current);
    if (s == null) return;
    showAdminMessage(messenger, 'فُعّل حتى ${l10n.dayMonthYear(s.endsAt)}.');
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
            'لم يغيّر كلمة المرور المؤقتة بعد.',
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
                  ? 'تجديد'
                  : 'تفعيل اشتراك',
              icon: InkIcons.package,
              compact: true,
              onPressed: _busy || d.disabled ? null : _activate,
            ),
            InkButton.secondary(
              label: 'إعادة تعيين كلمة المرور',
              icon: InkIcons.key,
              compact: true,
              onPressed: _busy ? null : _resetPassword,
            ),
            if (d.disabled)
              InkButton.secondary(
                label: 'إعادة التفعيل',
                icon: InkIcons.retry,
                compact: true,
                busy: _busy,
                onPressed: _enable,
              )
            else
              InkButton(
                label: 'إيقاف الحساب',
                icon: InkIcons.ban,
                kind: InkButtonKind.danger,
                compact: true,
                onPressed: _busy ? null : _disable,
              ),
          ],
        ),
        const InkSectionHeader('سجل الاشتراكات'),
        switch (history) {
          AsyncError(:final error) when !history.hasValue => InkErrorInline(
            title: 'تعذّر تحميل السجل',
            error: error,
            onRetry: () => ref.invalidate(dietitianHistoryProvider(d.id)),
          ),
          _ when !history.hasValue => const Skeleton(height: 120),
          AsyncData(:final value) when value.isEmpty => const InkEmpty(
            line: 'لا اشتراكات بعد.',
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
                    color: s.runningAt(now) ? c.brand : c.inkMuted,
                  ),
                  title: [
                    s.packageName ?? '—',
                    if (s.runningAt(now)) 'جارٍ',
                    if (s.upcomingAt(now)) 'قادم',
                  ].join(' · '),
                  subtitle:
                      '${l10n.dayMonthYear(s.startsAt)} – '
                      '${l10n.dayMonthYear(s.endsAt)}',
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
