import 'package:flutter/material.dart';

import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';

/// Material 3 window size classes, the one breakpoint vocabulary.
enum SizeClass { compact, medium, expanded }

SizeClass sizeClassOf(double width) => switch (width) {
  < 600 => SizeClass.compact,
  < 840 => SizeClass.medium,
  _ => SizeClass.expanded,
};

/// True when the user's text scale makes side-by-side tiles too tight.
bool largeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) > 22;

/// Caps [child] to a readable width and centres it, with the 20 pt
/// screen gutter.
class InkWidth extends StatelessWidget {
  const InkWidth({
    super.key,
    required this.child,
    this.max = InkSpace.maxContent,
    this.padded = true,
  });

  final Widget child;
  final double max;
  final bool padded;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: max),
        child: padded
            ? Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: InkSpace.gutter,
                ),
                child: child,
              )
            : child,
      ),
    );
  }
}

/// Sliver version of [InkWidth].
class SliverInkWidth extends StatelessWidget {
  const SliverInkWidth({
    super.key,
    required this.sliver,
    this.max = InkSpace.maxContent,
  });

  final Widget sliver;
  final double max;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.crossAxisExtent;
        final side = w > max ? (w - max) / 2 : 0.0;
        return SliverPadding(
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: side + InkSpace.gutter,
          ),
          sliver: sliver,
        );
      },
    );
  }
}

/// A root screen's frame: big title, optional trailing actions, slivers,
/// and room at the bottom for the floating nav. Pull to refresh.
class InkRootPage extends StatelessWidget {
  const InkRootPage({
    super.key,
    required this.title,
    required this.slivers,
    this.eyebrow,
    this.actions = const [],
    this.onRefresh,
    this.max = InkSpace.maxContent,
  });

  final String title;

  /// Small line above the title (a date, a count).
  final String? eyebrow;
  final List<Widget> actions;
  final List<Widget> slivers;
  final Future<void> Function()? onRefresh;
  final double max;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    Widget scroll = CustomScrollView(
      slivers: [
        SliverSafeArea(
          bottom: false,
          sliver: SliverInkWidth(
            max: max,
            sliver: SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  top: InkSpace.s4,
                  bottom: InkSpace.s5,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (eyebrow != null)
                            Text(
                              eyebrow!,
                              style: t.captionStrong.copyWith(
                                color: c.inkMuted,
                              ),
                            ),
                          Semantics(
                            header: true,
                            child: Text(title, style: t.title),
                          ),
                        ],
                      ),
                    ),
                    ...actions,
                  ],
                ),
              ),
            ),
          ),
        ),
        ...slivers,
        const SliverToBoxAdapter(
          child: SizedBox(height: InkSpace.navClearance + InkSpace.s4),
        ),
      ],
    );
    if (onRefresh != null) {
      scroll = RefreshIndicator(
        onRefresh: onRefresh!,
        color: c.ink,
        backgroundColor: c.surface,
        child: scroll,
      );
    }
    return ColoredBox(color: c.canvas, child: scroll);
  }
}

/// A pushed page's top row: back, then optional actions at the end.
class InkTopBar extends StatelessWidget {
  const InkTopBar({super.key, this.actions = const [], this.title});

  final List<Widget> actions;

  /// A small title shown in the bar (for pages whose big title scrolls).
  final String? title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: InkSpace.s2,
        vertical: InkSpace.s1,
      ),
      child: Row(
        children: [
          const InkBackButton(),
          const SizedBox(width: InkSpace.s2),
          Expanded(
            child: title == null
                ? const SizedBox.shrink()
                : Text(
                    title!,
                    style: context.type.bodyStrong,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
          ),
          ...actions,
        ],
      ),
    );
  }
}
