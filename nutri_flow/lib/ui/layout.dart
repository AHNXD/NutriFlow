import 'package:flutter/material.dart';

import '../theme/breakpoints.dart';
import '../theme/tokens.dart';

/// One top-level place in the app.
@immutable
class NavDestination {
  const NavDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// The app frame. The navigation control is chosen here, once, by window
/// width: a bottom bar on phones, a rail on tablets, a labelled rail on
/// laptops. Screens never pick their own.
class AdaptiveScaffold extends StatelessWidget {
  const AdaptiveScaffold({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.body,
    this.showBottomBar = true,
    this.railLeading,
  });

  final List<NavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final Widget body;

  /// Phones hide the bar on pushed screens (a plan, a form) to give them the
  /// full height; the rail on wider windows never hides.
  final bool showBottomBar;

  /// The brand mark at the top of the rail.
  final Widget? railLeading;

  @override
  Widget build(BuildContext context) {
    final size = context.windowSize;
    final p = context.palette;

    if (!size.hasRail) {
      return Scaffold(
        backgroundColor: p.canvas,
        body: body,
        bottomNavigationBar: showBottomBar
            ? DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: p.hairline,
                      width: context.metrics.hairlineWidth,
                    ),
                  ),
                ),
                child: NavigationBar(
                  selectedIndex: selectedIndex,
                  onDestinationSelected: onSelected,
                  destinations: [
                    for (final d in destinations)
                      NavigationDestination(
                        icon: Icon(d.icon),
                        selectedIcon: Icon(d.selectedIcon),
                        label: d.label,
                      ),
                  ],
                ),
              )
            : null,
      );
    }

    final extended = size.hasExtendedRail;
    return Scaffold(
      backgroundColor: p.canvas,
      body: Row(
        children: [
          SafeArea(
            child: NavigationRail(
              extended: extended,
              minExtendedWidth: context.metrics.sectionNavWidth,
              labelType: extended
                  ? NavigationRailLabelType.none
                  : NavigationRailLabelType.all,
              selectedIndex: selectedIndex,
              onDestinationSelected: onSelected,
              leading: railLeading,
              groupAlignment: -1,
              destinations: [
                for (final d in destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: Text(d.label),
                  ),
              ],
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: body),
        ],
      ),
    );
  }
}

/// A fixed-width list column beside flexible content — the plan's days next
/// to the selected day, the PDF pages next to the style panel. The first
/// child sits on the start side (the right in RTL).
class TwoPane extends StatelessWidget {
  const TwoPane({
    super.key,
    required this.start,
    required this.end,
    this.startWidth,
    this.endWidth,
  });

  final Widget start;
  final Widget end;

  /// Give one side a fixed width; the other flexes. Defaults to a fixed
  /// [start] of `listPaneWidth`.
  final double? startWidth;
  final double? endWidth;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final fixedEnd = endWidth != null;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (fixedEnd)
          Expanded(child: start)
        else
          SizedBox(width: startWidth ?? m.listPaneWidth, child: start),
        const VerticalDivider(width: 1),
        if (fixedEnd)
          SizedBox(width: endWidth, child: end)
        else
          Expanded(child: end),
      ],
    );
  }
}

/// A vertical list of sections (the banks) on medium and wider windows. The
/// selected one is filled with the pale accent.
class SectionNav extends StatelessWidget {
  const SectionNav({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
    this.header,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    return ColoredBox(
      color: p.surface,
      child: ListView(
        padding: EdgeInsetsDirectional.symmetric(vertical: m.s3),
        children: [
          ?header,
          for (var i = 0; i < labels.length; i++)
            Padding(
              padding: EdgeInsetsDirectional.symmetric(
                horizontal: m.s2,
                vertical: m.s1 / 2,
              ),
              child: Semantics(
                selected: i == selectedIndex,
                button: true,
                child: Material(
                  color: i == selectedIndex ? p.accentWeak : Colors.transparent,
                  borderRadius: m.controlRadius,
                  child: InkWell(
                    borderRadius: m.controlRadius,
                    onTap: () => onSelected(i),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: m.hitTarget),
                      child: Padding(
                        padding: EdgeInsetsDirectional.symmetric(
                          horizontal: m.s3,
                          vertical: m.s2,
                        ),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            labels[i],
                            style: context.text.labelLarge?.copyWith(
                              color: i == selectedIndex ? p.accent : p.ink,
                            ),
                          ),
                        ),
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
