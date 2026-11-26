import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/features/admin/admin_providers.dart';
import 'package:nutri_flow/features/admin/app_settings_screen.dart';
import 'package:nutri_flow/features/admin/dietitians_screen.dart';
import 'package:nutri_flow/features/admin/overview_screen.dart';
import 'package:nutri_flow/features/admin/packages_screen.dart';
import 'package:nutri_flow/features/admin/shared_foods_screen.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/brand.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/brand.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

enum AdminTab {
  overview(InkIcons.home),
  dietitians(InkIcons.patients),
  packages(InkIcons.package),
  foods(InkIcons.globe),
  settings(InkIcons.settings);

  const AdminTab(this.icon);
  final InkIcons icon;

  String label(AppLocalizations l10n) => switch (this) {
    overview => l10n.adminTabOverview,
    dietitians => l10n.adminTabDietitians,
    packages => l10n.adminTabPackages,
    foods => l10n.adminTabSharedFoods,
    settings => l10n.adminTabSettings,
  };

  /// The bottom bar's label: five tabs share a phone's width, so the two
  /// long names have a short one there ("Home", "Foods"). Page titles and
  /// the side rail keep [label].
  String barLabel(AppLocalizations l10n) => switch (this) {
    overview => l10n.adminBarOverview,
    foods => l10n.adminBarFoods,
    _ => label(l10n),
  };
}

/// Lets the overview jump to the dietitian list with a filter.
class AdminShellScope extends InheritedWidget {
  const AdminShellScope({
    required this.select,
    required super.child,
    super.key,
  });

  final ValueChanged<AdminTab> select;

  static AdminShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AdminShellScope>();

  @override
  bool updateShouldNotify(AdminShellScope old) => false;
}

/// The admin area. Admins manage accounts, packages, subscriptions, the
/// shared food bank and the app-wide settings; they never see patients or
/// plans. A bottom bar on compact widths, a side rail from medium up.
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
              AdminTab.settings => const AppSettingsScreen(),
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
              // The rail shows the lockup; the pages beside it do not
              // repeat it.
              ? BrandScope(
                  shown: true,
                  child: Row(
                    children: [
                      _AdminRail(current: _tab, onSelect: _select),
                      VerticalDivider(width: 1, color: context.ink.hairline),
                      Expanded(child: pages),
                    ],
                  ),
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
    final l10n = AppLocalizations.of(context);
    final labels = [for (final tab in AdminTab.values) tab.barLabel(l10n)];
    return FrostedBar(
      padding: const EdgeInsetsDirectional.all(InkSpace.s1 + 2),
      child: LayoutBuilder(
        builder: (context, box) {
          final widths = _tabWidths(context, labels, box.maxWidth);
          return Row(
            children: [
              for (final (i, tab) in AdminTab.values.indexed)
                SizedBox(
                  width: widths[i],
                  child: Semantics(
                    button: true,
                    selected: tab == current,
                    label: labels[i],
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
                                labels[i],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style:
                                    (tab == current
                                            ? t.captionStrong
                                            : t.caption)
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
          );
        },
      ),
    );
  }

  /// Each tab's width. When every label fits whole (measured in the
  /// selected, bolder style, at the reader's text size), each tab gets its
  /// label's width plus an equal share of what is left, so a short label
  /// lends its room to a long one. Otherwise the tabs share the bar
  /// equally and a label that cannot fit ends in an ellipsis.
  static List<double> _tabWidths(
    BuildContext context,
    List<String> labels,
    double available,
  ) {
    final style = context.type.captionStrong;
    final direction = Directionality.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final locale = Localizations.maybeLocaleOf(context);
    double need(String label) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: direction,
        textScaler: scaler,
        locale: locale,
        maxLines: 1,
      )..layout();
      final width = painter.width.ceilToDouble() + 1;
      painter.dispose();
      return width;
    }

    final needs = [for (final label in labels) need(label)];
    final total = needs.fold<double>(0, (sum, w) => sum + w);
    if (!available.isFinite || total > available) {
      return [for (final _ in labels) available / labels.length];
    }
    final spare = (available - total) / labels.length;
    return [for (final w in needs) w + spare];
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
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: SizedBox(
        width: 232,
        child: Padding(
          padding: const EdgeInsetsDirectional.all(InkSpace.s3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsetsDirectional.symmetric(
                  horizontal: InkSpace.s3,
                  vertical: InkSpace.s4,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: BrandLockup(height: BrandSize.lockupSmall),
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
                    semanticLabel: tab.label(l10n),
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
                              tab.label(l10n),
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
