import 'package:flutter/material.dart';

import '../components/ink_icon.dart';
import '../components/page.dart';
import '../components/sheets.dart';
import '../components/surfaces.dart';
import '../icons/ink_icons.dart';
import '../routes.dart';
import '../screens/food_bank/food_bank_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/patients/patients_screen.dart';
import '../screens/plans/plans_screen.dart';
import '../theme/ink_tokens.dart';

enum InkTab {
  home('الرئيسية', InkIcons.home),
  patients('المرضى', InkIcons.patients),
  food('الأطعمة', InkIcons.apple),
  plans('الخطط', InkIcons.plans);

  const InkTab(this.label, this.icon);
  final String label;
  final InkIcons icon;
}

/// Lets a root screen switch tabs (Home's tiles jump to Patients, Plans).
class InkShellScope extends InheritedWidget {
  const InkShellScope({super.key, required this.select, required super.child});

  final ValueChanged<InkTab> select;

  static InkShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<InkShellScope>();

  @override
  bool updateShouldNotify(InkShellScope old) => false;
}

/// Root of the v2 app. Four root screens kept alive in an IndexedStack;
/// everything opened from them is pushed full-screen over the nav.
class InkShell extends StatefulWidget {
  const InkShell({super.key, this.initial = InkTab.home});

  final InkTab initial;

  @override
  State<InkShell> createState() => _InkShellState();
}

class _InkShellState extends State<InkShell> {
  late InkTab _tab = widget.initial;

  void _select(InkTab tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _tab == InkTab.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(InkTab.home);
      },
      child: InkShellScope(
        select: _select,
        child: Scaffold(
          body: Stack(
            children: [
              IndexedStack(
                index: _tab.index,
                children: [
                  for (final t in InkTab.values)
                    TickerMode(
                      enabled: t == _tab,
                      child: switch (t) {
                        InkTab.home => const HomeScreen(),
                        InkTab.patients => const PatientsScreen(),
                        InkTab.food => const FoodBankScreen(),
                        InkTab.plans => const PlansScreen(),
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
                          onCreate: () => showCreateSheet(context),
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

  final InkTab current;
  final ValueChanged<InkTab> onSelect;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final items = [
      for (final t in InkTab.values)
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

  final InkTab tab;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final color = active ? c.onInverse : c.onInverseMuted;
    return Semantics(
      button: true,
      selected: active,
      label: tab.label,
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
                  tab.label,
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
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: InkSpace.s1),
      child: Tooltip(
        message: 'إنشاء',
        child: Semantics(
          button: true,
          label: 'إنشاء: مريض، خطة، حساب سريع، أو صنف',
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
      void go(Future<void> Function(BuildContext) action) {
        Navigator.of(sheet).pop();
        action(context);
      }

      return InkSheetScaffold(
        title: 'ابدأ',
        children: [
          _CreateGrid(
            entries: [
              (
                InkIcons.userPlus,
                'مريض جديد',
                'خطة أولى باسم جديد',
                () => go((c) => openNewPlan(c, newPatient: true)),
              ),
              (
                InkIcons.plans,
                'خطة جديدة',
                'لمريض حالي أو جديد',
                () => go((c) => openNewPlan(c)),
              ),
              (
                InkIcons.calculator,
                'حساب سريع',
                'السعرات والماكروز والحصص',
                () => go((c) => openCalculator(c)),
              ),
              (
                InkIcons.apple,
                'صنف جديد',
                'إلى بنك الأطعمة',
                () => go(openNewFood),
              ),
            ],
          ),
        ],
      );
    },
  );
}

class _CreateGrid extends StatelessWidget {
  const _CreateGrid({required this.entries});

  final List<(InkIcons, String, String, VoidCallback)> entries;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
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
                  semanticLabel: '$title. $line',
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
