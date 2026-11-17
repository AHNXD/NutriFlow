import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/features/admin/admin_feedback.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/features/admin/admin_providers.dart';
import 'package:nutri_flow/features/admin/dietitian_sheets.dart';
import 'package:nutri_flow/features/admin/standing.dart';
import 'package:nutri_flow/routing/routes.dart';
import 'package:nutri_flow/services/admin_service.dart';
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
  String? _selectedId;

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
      final q = ref.read(dietitianQueryProvider);
      ref.read(dietitianQueryProvider.notifier).state = q.copyWith(
        search: text.trim(),
      );
    });
  }

  Future<void> _create() async {
    final created = await showNewDietitianSheet(context);
    if (created != null && mounted) {
      setState(() => _selectedId = created.summary.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(dietitianQueryProvider);
    final list = ref.watch(dietitiansProvider);
    return LayoutBuilder(
      builder: (context, box) {
        final twoPane = box.maxWidth >= 840;
        final items = list.valueOrNull?.items ?? const <DietitianSummary>[];
        final selected = items.where((d) => d.id == _selectedId).firstOrNull;
        final listPane = InkRootPage(
          title: 'الأخصائيون',
          eyebrow: list.hasValue ? '${list.requireValue.total}' : null,
          max: twoPane ? 520 : InkSpace.maxContent,
          onRefresh: () => ref.read(dietitiansProvider.notifier).refresh(),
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
                            onTap: () {
                              if (twoPane) {
                                setState(() => _selectedId = d.id);
                              } else {
                                Navigator.of(context, rootNavigator: true).push(
                                  inkRoute<void>(
                                    (_) => DietitianDetailPage(id: d.id),
                                  ),
                                );
                              }
                            },
                          ),
                      ],
                    ),
                    if (list.requireValue.hasMore)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          top: InkSpace.s3,
                        ),
                        child: InkButton.secondary(
                          label: 'عرض المزيد',
                          busy: list.requireValue.loadingMore,
                          onPressed: () =>
                              ref.read(dietitiansProvider.notifier).loadMore(),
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
class DietitianDetailPage extends ConsumerWidget {
  const DietitianDetailPage({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref
        .watch(dietitiansProvider)
        .valueOrNull
        ?.items
        .where((x) => x.id == id)
        .firstOrNull;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const InkTopBar(),
            Expanded(
              child: d == null
                  ? const Center(child: InkEmpty(line: 'الحساب غير موجود.'))
                  : DietitianDetail(dietitian: d),
            ),
          ],
        ),
      ),
    );
  }
}

/// One dietitian: account, standing, actions, subscription history.
class DietitianDetail extends ConsumerStatefulWidget {
  const DietitianDetail({required this.dietitian, super.key});

  final DietitianSummary dietitian;

  @override
  ConsumerState<DietitianDetail> createState() => _DietitianDetailState();
}

class _DietitianDetailState extends ConsumerState<DietitianDetail> {
  bool _busy = false;

  Future<void> _run(
    Future<void> Function(AdminService s) action, {
    required String success,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action(ref.read(adminServiceProvider));
      await ref.read(dietitiansProvider.notifier).refresh();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(success)));
    } on Exception catch (e, s) {
      showAdminFailure(messenger, e, s, during: success);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    final d = widget.dietitian;
    final ok = await confirmInk(
      context,
      title: 'إعادة تعيين كلمة المرور؟',
      body:
          'تتوقف كلمة مرور ${d.fullName} الحالية فورًا، ويدخل بكلمة مؤقتة جديدة تظهر لك مرة واحدة.',
      confirmLabel: 'إعادة التعيين',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final pw = await ref.read(adminServiceProvider).resetPassword(d.id);
      if (!mounted) return;
      await showTemporaryPassword(
        context,
        name: d.fullName,
        email: d.email,
        password: pw,
      );
      await ref.read(dietitiansProvider.notifier).refresh();
    } on Exception catch (e, s) {
      if (mounted) {
        showAdminFailure(
          ScaffoldMessenger.of(context),
          e,
          s,
          during: 'reset password',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disable() async {
    final d = widget.dietitian;
    final ok = await confirmInk(
      context,
      title: 'إيقاف حساب ${d.fullName}؟',
      body:
          'يُسجَّل خروجه من كل الأجهزة ولا يستطيع الدخول حتى تعيد تفعيله. بياناته واشتراكه يبقيان كما هما.',
      confirmLabel: 'إيقاف الحساب',
    );
    if (!ok || !mounted) return;
    await _run(
      (s) => s.setDisabled(d.id, disabled: true),
      success: 'أُوقف الحساب.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.dietitian;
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
        if ((d.phone ?? '').isNotEmpty)
          Text(Format.ltr(d.phone!), style: t.body.copyWith(color: c.inkMuted)),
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
              onPressed: _busy || d.disabled
                  ? null
                  : () async {
                      final s = await showActivateSheet(context, d);
                      if (s != null && context.mounted) {
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              content: Text(
                                'فُعّل حتى ${Format.dayMonthYear(s.endsAt)}.',
                              ),
                            ),
                          );
                      }
                    },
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
                onPressed: () => _run(
                  (s) => s.setDisabled(d.id, disabled: false),
                  success: 'أُعيد تفعيل الحساب.',
                ),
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
                      '${Format.dayMonthYear(s.startsAt)} – ${Format.dayMonthYear(s.endsAt)}',
                  trailing: s.price == null
                      ? null
                      : Text(
                          Format.ltr(
                            '${Format.num(s.price!, places: 2)} ${s.currency ?? ''}',
                          ),
                          style: t.caption,
                        ),
                ),
            ],
          ),
        },
      ],
    );
  }
}
