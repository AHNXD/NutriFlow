import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nutri_flow/features/food_bank/food_bank_screen.dart';
import 'package:nutri_flow/features/home/home_screen.dart';
import 'package:nutri_flow/features/patients/patients_screen.dart';
import 'package:nutri_flow/features/plans/plans_screen.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/routing/routes.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

enum AppTab {
  home(InkIcons.home),
  patients(InkIcons.patients),
  food(InkIcons.apple),
  plans(InkIcons.plans);

  const AppTab(this.icon);
  final InkIcons icon;

  /// The tab's name in the navigation bar.
  String label(AppLocalizations l10n) => switch (this) {
    home => l10n.navHome,
    patients => l10n.navPatients,
    food => l10n.navFoods,
    plans => l10n.navPlans,
  };
}

/// Lets a root screen switch tabs (Home's tiles jump to Patients, Plans).
class AppShellScope extends InheritedWidget {
  const AppShellScope({required this.select, required super.child, super.key});

  final ValueChanged<AppTab> select;

  static AppShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppShellScope>();

  @override
  bool updateShouldNotify(AppShellScope old) => false;
}

/// Root of the v2 app. Four root screens kept alive in an IndexedStack;
/// everything opened from them is pushed full-screen over the nav.
class AppShell extends StatefulWidget {
  const AppShell({super.key, this.initial = AppTab.home});

  final AppTab initial;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late AppTab _tab = widget.initial;

  void _select(AppTab tab) => setState(() => _tab = tab);

  void _openCreate() => unawaited(showCreateSheet(context));

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _tab == AppTab.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(AppTab.home);
      },
      child: AppShellScope(
        select: _select,
        child: Scaffold(
          body: Stack(
            children: [
              IndexedStack(
                index: _tab.index,
                children: [
                  for (final t in AppTab.values)
                    TickerMode(
                      enabled: t == _tab,
                      child: switch (t) {
                        AppTab.home => const HomeScreen(),
                        AppTab.patients => const PatientsScreen(),
                        AppTab.food => const FoodBankScreen(),
                        AppTab.plans => const PlansScreen(),
                      },
                    ),
                ],
              ),
              PositionedDirectional(
                start: 0,
                end: 0,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  minimum: const EdgeInsets.only(bottom: InkSpace.s3),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: InkSpace.gutter - 4,
                        ),
                        child: _FloatingNav(
                          current: _tab,
                          onSelect: _select,
                          onCreate: _openCreate,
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

class _FloatingNav extends StatelessWidget {
  const _FloatingNav({
    required this.current,
    required this.onSelect,
    required this.onCreate,
  });

  final AppTab current;
  final ValueChanged<AppTab> onSelect;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final items = [
      for (final t in AppTab.values)
        Expanded(
          child: _NavItem(
            tab: t,
            active: t == current,
            onTap: () => onSelect(t),
          ),
        ),
    ];
    return FrostedBar(
      padding: const EdgeInsetsDirectional.all(InkSpace.s1 + 2),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        child: Row(
          children: [
            ...items.take(2),
            _CreateButton(onTap: onCreate),
            ...items.skip(2),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.active,
    required this.onTap,
  });

  final AppTab tab;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final label = tab.label(AppLocalizations.of(context));
    final color = active ? c.onInverse : c.onInverseMuted;
    return Semantics(
      button: true,
      selected: active,
      label: label,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        shape: InkSpace.pill,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: InkSpace.navHeight - 12,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                InkIcon(tab.icon, color: color),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.3),
                  style: (active ? t.captionStrong : t.caption).copyWith(
                    color: color,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 3),
                // The lime dot: the active destination's third signal, after
                // the brighter label and its weight.
                AnimatedScale(
                  scale: active ? 1 : 0,
                  duration: context.motionFor(context.motion.quick),
                  curve: context.motion.easeOut,
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: c.accent,
                      shape: BoxShape.circle,
                    ),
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

class _CreateButton extends StatelessWidget {
  const _CreateButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: InkSpace.s1),
      child: Tooltip(
        message: l10n.routingCreate,
        child: Semantics(
          button: true,
          label: l10n.routingCreateSemantics,
          excludeSemantics: true,
          child: Material(
            color: c.accent,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: SizedBox.square(
                dimension: 52,
                child: Center(
                  child: InkIcon(InkIcons.plus, size: 26, color: c.onAccent),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The "+" sheet: four ways to start something.
Future<void> showCreateSheet(BuildContext context) {
  return showInkSheet<void>(
    context,
    builder: (sheet) {
      final l10n = AppLocalizations.of(sheet);
      void go(Future<void> Function(BuildContext) action) {
        Navigator.of(sheet).pop();
        unawaited(_open(context, action));
      }

      return InkSheetScaffold(
        title: l10n.routingCreateSheetTitle,
        children: [
          _CreateGrid(
            entries: [
              (
                InkIcons.userPlus,
                l10n.actionNewPatient,
                l10n.routingCreatePatientLine,
                () => go(openNewPatient),
              ),
              (
                InkIcons.plans,
                l10n.actionNewPlan,
                l10n.routingCreatePlanLine,
                () => go(openNewPlan),
              ),
              (
                InkIcons.calculator,
                l10n.routingCreateQuickCalc,
                l10n.routingCreateQuickCalcLine,
                () => go(openCalculator),
              ),
              (
                InkIcons.apple,
                l10n.actionNewFood,
                l10n.routingCreateFoodLine,
                () => go(openNewFood),
              ),
            ],
          ),
        ],
      );
    },
  );
}

/// Opening a page or sheet: nothing for the user to retry, but a failure
/// is logged instead of vanishing. An [Error] is a bug and propagates.
Future<void> _open(
  BuildContext context,
  Future<void> Function(BuildContext) action,
) async {
  try {
    await action(context);
  } on Exception catch (e, s) {
    debugLog('create sheet: opening failed: $e\n$s');
  }
}

class _CreateGrid extends StatelessWidget {
  const _CreateGrid({required this.entries});

  final List<(InkIcons, String, String, VoidCallback)> entries;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final l10n = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final cols = box.maxWidth >= 340 && !largeText(context) ? 2 : 1;
        final w = (box.maxWidth - InkSpace.s2 * (cols - 1)) / cols;
        return Wrap(
          spacing: InkSpace.s2,
          runSpacing: InkSpace.s2,
          children: [
            for (final (i, (icon, title, line, onTap)) in entries.indexed)
              SizedBox(
                width: w,
                child: InkTile.card(
                  // The first two start a plan: the brand pair. The tools
                  // after them stay quiet.
                  tone: i < 2 ? InkTileTone.brand : InkTileTone.sunken,
                  onTap: onTap,
                  padding: const EdgeInsetsDirectional.all(InkSpace.s3),
                  semanticLabel: l10n.routingCreateEntrySemantics(title, line),
                  child: ExcludeSemantics(
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i < 2 ? c.onBrandAccent : c.surface,
                          ),
                          child: InkIcon(
                            icon,
                            size: InkSpace.iconSmall,
                            color: i < 2 ? c.brand : c.ink,
                          ),
                        ),
                        const SizedBox(width: InkSpace.s3),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: t.bodyStrong.copyWith(
                                  color: i < 2 ? c.onBrand : c.ink,
                                ),
                              ),
                              Text(
                                line,
                                style: t.caption.copyWith(
                                  color: i < 2 ? c.onBrandMuted : c.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
