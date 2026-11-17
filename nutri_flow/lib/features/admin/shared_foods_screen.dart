import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/features/admin/admin_feedback.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/features/admin/admin_providers.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// Pattern: List / Index. Moderation of the foods every dietitian sees:
/// hide one (it stays with its owner) or delete it.
class SharedFoodsScreen extends ConsumerStatefulWidget {
  const SharedFoodsScreen({super.key});

  @override
  ConsumerState<SharedFoodsScreen> createState() => _SharedFoodsScreenState();
}

class _SharedFoodsScreenState extends ConsumerState<SharedFoodsScreen> {
  final _search = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(const InkMotion().change, () {
      ref.read(sharedFoodQueryProvider.notifier).state = text.trim();
    });
  }

  Future<void> _toggle(SharedFood f) async {
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(sharedFoodsProvider.notifier);
    try {
      await notifier.setHidden(f, hidden: !f.hidden);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              f.hidden ? 'عاد «${f.name}» ظاهرًا.' : 'أُخفي «${f.name}».',
            ),
            action: SnackBarAction(
              label: 'تراجع',
              onPressed: () => _undoHidden(notifier, f),
            ),
          ),
        );
    } on Exception catch (e, s) {
      showAdminFailure(messenger, e, s, during: 'hide food');
    }
  }

  /// Puts the row back. Void, so the Undo button never drops a failure.
  void _undoHidden(SharedFoodsNotifier notifier, SharedFood f) {
    final messenger = ScaffoldMessenger.of(context);
    unawaited(
      notifier.setHidden(f, hidden: f.hidden).catchError((
        Object e,
        StackTrace s,
      ) {
        showAdminFailure(messenger, e, s, during: 'undo hide food');
      }),
    );
  }

  Future<void> _delete(SharedFood f) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await confirmInk(
      context,
      title: 'حذف «${f.name}» نهائيًا؟',
      body:
          'يُحذف من بنك ${f.ownerName ?? 'صاحبه'} ومن البحث العام. الخطط التي استخدمته تحتفظ بنسختها منه.',
      confirmLabel: 'حذف الصنف',
    );
    if (!ok) return;
    try {
      await ref.read(sharedFoodsProvider.notifier).delete(f);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('حُذف «${f.name}».')));
    } on Exception catch (e, s) {
      showAdminFailure(messenger, e, s, during: 'delete food');
    }
  }

  void _loadMore() => runOrSay(
    ScaffoldMessenger.of(context),
    ref.read(sharedFoodsProvider.notifier).loadMore,
    during: 'load more shared foods',
  );
  @override
  Widget build(BuildContext context) {
    final foods = ref.watch(sharedFoodsProvider);
    final query = ref.watch(sharedFoodQueryProvider);
    final loaded = foods.valueOrNull;
    final all = loaded?.items ?? const <SharedFood>[];
    final c = context.ink;
    return InkRootPage(
      title: 'الأطعمة العامة',
      onRefresh: () => ref.refresh(sharedFoodsProvider.future),
      slivers: [
        SliverInkWidth(
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(bottom: InkSpace.s4),
              child: InkSearchField(
                controller: _search,
                hint: 'ابحث باسم الصنف',
                onChanged: _onSearch,
              ),
            ),
          ),
        ),
        SliverInkWidth(
          sliver: switch (foods) {
            AsyncError(:final error) when !foods.hasValue => SliverToBoxAdapter(
              child: InkErrorInline(
                title: 'تعذّر تحميل الأطعمة',
                error: error,
                onRetry: () => ref.invalidate(sharedFoodsProvider),
              ),
            ),
            _ when !foods.hasValue => const SliverToBoxAdapter(
              child: DelayedReveal(child: Skeleton(height: 240)),
            ),
            _ when all.isEmpty => SliverToBoxAdapter(
              child: InkEmpty(
                line: query.isEmpty
                    ? 'لا أطعمة عامة بعد.'
                    : 'لا نتائج لـ «$query».',
              ),
            ),
            _ => SliverList.list(
              children: [
                InkGroup(
                  children: [
                    for (final f in all)
                      InkRow(
                        title: f.name,
                        subtitle: [
                          if (f.ownerName != null) f.ownerName!,
                          if (f.hidden) 'مخفي',
                        ].join(' · '),
                        titleStyle: f.hidden
                            ? context.type.bodyStrong.copyWith(
                                color: c.inkMuted,
                              )
                            : null,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _Action(
                              icon: f.hidden ? InkIcons.eye : InkIcons.eyeOff,
                              tooltip: f.hidden ? 'إظهار' : 'إخفاء',
                              onPressed: () => _toggle(f),
                            ),
                            _Action(
                              icon: InkIcons.trash,
                              tooltip: 'حذف',
                              onPressed: () => _delete(f),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                if (loaded != null && loaded.hasMore)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: InkSpace.s3),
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
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final InkIcons icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    icon: InkIcon(icon, color: context.ink.ink),
  );
}
