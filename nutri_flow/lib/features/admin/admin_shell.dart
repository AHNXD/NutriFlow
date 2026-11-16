import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/features/admin/admin_providers.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/surfaces.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/features/admin/dietitians_screen.dart';
import 'package:nutri_flow/features/admin/overview_screen.dart';
import 'package:nutri_flow/features/admin/packages_screen.dart';
import 'package:nutri_flow/features/admin/shared_foods_screen.dart';

enum AdminTab {
  overview('نظرة عامة', InkIcons.home),
  dietitians('الأخصائيون', InkIcons.patients),
  packages('الباقات', InkIcons.package),
  foods('الأطعمة العامة', InkIcons.globe);

  const AdminTab(this.label, this.icon);
  final String label;
  final InkIcons icon;
}

/// Lets the overview jump to the dietitian list with a filter.
class AdminShellScope extends InheritedWidget {
  const AdminShellScope({
    super.key,
    required this.select,
    required super.child,
  });

  final ValueChanged<AdminTab> select;

  static AdminShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AdminShellScope>();

  @override
  bool updateShouldNotify(AdminShellScope old) => false;
}

/// The admin area. Admins manage accounts, packages, subscriptions and the
/// shared food bank; they never see patients or plans. A bottom bar on
/// compact widths, a side rail from medium up.
class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key, this.initial = AdminTab.overview});

  final AdminTab initial;

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  late AdminTab _tab = widget.initial;

  void _select(AdminTab tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    final wide =
        sizeClassOf(MediaQuery.sizeOf(context).width) != SizeClass.compact;
    final pages = IndexedStack(
      index: _tab.index,
      children: [
        for (final t in AdminTab.values)
          TickerMode(
            enabled: t == _tab,
            child: switch (t) {
              AdminTab.overview => const AdminOverviewScreen(),
              AdminTab.dietitians => const DietitiansScreen(),
              AdminTab.packages => const PackagesScreen(),
              AdminTab.foods => const SharedFoodsScreen(),
            },
          ),
      ],
    );
    return PopScope(
      canPop: _tab == AdminTab.overview,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(AdminTab.overview);
      },
      child: AdminShellScope(
        select: _select,
        child: Scaffold(
          body: wide
              ? Row(
                  children: [
                    _AdminRail(current: _tab, onSelect: _select),
                    VerticalDivider(width: 1, color: context.ink.hairline),
                    Expanded(child: pages),
                  ],
                )
              : Stack(
                  children: [
                    pages,
                    PositionedDirectional(
                      start: 0,
                      end: 0,
                      bottom: 0,
                      child: SafeArea(
                        top: false,
                        minimum: const EdgeInsets.only(bottom: InkSpace.s3),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: InkSpace.maxForm,
                            ),
                            child: Padding(
                              padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: InkSpace.gutter - 4,
                              ),
                              child: _AdminBottomBar(
                                current: _tab,
                                onSelect: _select,
                              ),
                            ),
                          ),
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

/// Opens the dietitian list filtered to [standing] (from the overview).
void showDietitians(BuildContext context, WidgetRef ref, Standing? standing) {
  ref.read(dietitianQueryProvider.notifier).state = DietitianQuery(
    standing: standing,
  );
  AdminShellScope.maybeOf(context)?.select(AdminTab.dietitians);
}

class _AdminBottomBar extends StatelessWidget {
  const _AdminBottomBar({required this.current, required this.onSelect});

  final AdminTab current;
  final ValueChanged<AdminTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    return FrostedBar(
      padding: const EdgeInsetsDirectional.all(InkSpace.s1 + 2),
      child: Row(
        children: [
          for (final tab in AdminTab.values)
            Expanded(
              child: Semantics(
                button: true,
                selected: tab == current,
                label: tab.label,
                excludeSemantics: true,
                child: Material(
                  type: MaterialType.transparency,
                  shape: InkSpace.pill,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onSelect(tab),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: InkSpace.navHeight - 12,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          InkIcon(
                            tab.icon,
                            color: tab == current
                                ? c.onInverse
                                : c.onInverseMuted,
                          ),
                          const SizedBox(height: InkSpace.s1),
                          Text(
                            tab.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textScaler: MediaQuery.textScalerOf(
                              context,
                            ).clamp(maxScaleFactor: 1.3),
                            style:
                                (tab == current ? t.captionStrong : t.caption)
                                    .copyWith(
                                      color: tab == current
                                          ? c.onInverse
                                          : c.onInverseMuted,
                                    ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AdminRail extends StatelessWidget {
  const _AdminRail({required this.current, required this.onSelect});

  final AdminTab current;
  final ValueChanged<AdminTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    return SafeArea(
      child: SizedBox(
        width: 232,
        child: Padding(
          padding: const EdgeInsetsDirectional.all(InkSpace.s3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: InkSpace.s3,
                  vertical: InkSpace.s4,
                ),
                child: Text(
                  'NutriFlow',
                  style: t.number.copyWith(color: c.inkMuted),
                ),
              ),
              for (final tab in AdminTab.values)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    bottom: InkSpace.s1,
                  ),
                  child: InkTile.card(
                    tone: tab == current
                        ? InkTileTone.selected
                        : InkTileTone.surface,
                    onTap: () => onSelect(tab),
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: InkSpace.s3,
                      vertical: InkSpace.s3,
                    ),
                    semanticLabel: tab.label,
                    child: ExcludeSemantics(
                      child: Row(
                        children: [
                          InkIcon(
                            tab.icon,
                            color: tab == current ? c.onSelected : c.ink,
                          ),
                          const SizedBox(width: InkSpace.s3),
                          Expanded(
                            child: Text(
                              tab.label,
                              style: t.bodyStrong.copyWith(
                                color: tab == current ? c.onSelected : c.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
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
