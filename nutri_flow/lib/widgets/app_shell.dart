import 'package:flutter/material.dart';

import '../screens/banks/banks_screen.dart';
import '../screens/calculator/calculator_screen.dart';
import '../screens/plan_builder/plans_list_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../ui/layout.dart';

/// The four places in the app, in the order they appear in the bottom bar
/// and the rail.
const appDestinations = <NavDestination>[
  NavDestination(
    label: 'الخطط',
    icon: Icons.event_note_outlined,
    selectedIcon: Icons.event_note,
  ),
  NavDestination(
    label: 'الآلة الحاسبة',
    icon: Icons.calculate_outlined,
    selectedIcon: Icons.calculate,
  ),
  NavDestination(
    label: 'البنوك',
    icon: Icons.menu_book_outlined,
    selectedIcon: Icons.menu_book,
  ),
  NavDestination(
    label: 'الإعدادات',
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
  ),
];

Widget _rootFor(int index) => switch (index) {
  0 => const PlansListScreen(),
  1 => const CalculatorScreen(),
  2 => const BanksScreen(),
  _ => const SettingsScreen(),
};

/// Root of the signed-in app.
///
/// Each destination owns a navigator, kept alive while another destination
/// is showing — so switching away from the calculator or out of a plan and
/// back finds it as it was. Screens opened from a destination stay inside
/// its content area: on a tablet the rail never disappears. On a phone the
/// bottom bar shows on the four root screens and hides on screens opened
/// from them, which get the full height.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  // Each destination's observer also hands the shell that destination's
  // navigator, to pop or reset it from outside.
  final _depths = List.generate(
    appDestinations.length,
    (_) => ValueNotifier<int>(0),
  );
  late final _observers = [for (final d in _depths) _DepthObserver(d)];

  @override
  void dispose() {
    for (final d in _depths) {
      d.dispose();
    }
    super.dispose();
  }

  void _select(int index) {
    if (index == _index) {
      // Selecting the current destination again returns to its first screen.
      _observers[index].navigator?.popUntil((r) => r.isFirst);
      return;
    }
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    return NavigatorPopHandler<Object?>(
      onPopWithResult: (_) => _observers[_index].navigator?.maybePop(),
      child: ValueListenableBuilder<int>(
        valueListenable: _depths[_index],
        builder: (context, depth, _) => AdaptiveScaffold(
          destinations: appDestinations,
          selectedIndex: _index,
          onSelected: _select,
          showBottomBar: depth <= 1,
          body: IndexedStack(
            index: _index,
            children: [
              for (var i = 0; i < appDestinations.length; i++)
                HeroControllerScope.none(
                  child: Navigator(
                    observers: [_observers[i]],
                    onGenerateRoute: (_) =>
                        MaterialPageRoute<void>(builder: (_) => _rootFor(i)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Counts the full-screen routes on one destination's stack (sheets and
/// dialogs do not count), so the shell knows whether it is at a root screen.
class _DepthObserver extends NavigatorObserver {
  _DepthObserver(this.depth);

  final ValueNotifier<int> depth;

  void _set(int value) {
    // Navigator callbacks can fire mid-build; defer the notification.
    WidgetsBinding.instance.addPostFrameCallback((_) => depth.value = value);
  }

  int _count = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) _set(++_count);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) _set(--_count);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) _set(--_count);
  }
}
