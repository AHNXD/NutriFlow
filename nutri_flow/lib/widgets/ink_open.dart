import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';

/// A list item that opens into its page: the item's card grows into the
/// page (container transform). Reduced motion: the page simply appears.
class InkOpen extends StatelessWidget {
  const InkOpen({
    super.key,
    required this.closed,
    required this.open,
    this.radius = InkSpace.cardRadius,
    this.closedColor,
  });

  /// Builds the item; call the callback to open.
  final Widget Function(BuildContext, VoidCallback open) closed;
  final WidgetBuilder open;
  final BorderRadius radius;
  final Color? closedColor;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    return OpenContainer<void>(
      useRootNavigator: true,
      transitionType: ContainerTransitionType.fadeThrough,
      transitionDuration: context.motionFor(context.motion.open),
      closedElevation: 0,
      openElevation: 0,
      closedColor: closedColor ?? c.surface,
      openColor: c.canvas,
      middleColor: c.canvas,
      closedShape: RoundedRectangleBorder(borderRadius: radius),
      tappable: false,
      // During the transition the container draws the closed item outside
      // any Material, and its InkWell would throw ("No Material widget
      // found") — a red frame on every open and close. A transparent
      // Material here gives it one wherever it is drawn.
      closedBuilder: (context, action) => Material(
        type: MaterialType.transparency,
        child: closed(context, action),
      ),
      openBuilder: (context, _) => open(context),
    );
  }
}
