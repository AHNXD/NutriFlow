import 'package:flutter/material.dart';

import '../theme/breakpoints.dart';
import '../theme/tokens.dart';

/// How wide a page's content may grow.
enum ContentSize {
  /// Lists and records.
  content,

  /// Form pages: one narrow column.
  form,

  /// No cap — the content fills its pane (two-pane bodies).
  full,
}

double _maxWidthFor(AppMetrics m, ContentSize size) => switch (size) {
  ContentSize.content => m.contentMaxWidth,
  ContentSize.form => m.formMaxWidth,
  ContentSize.full => double.infinity,
};

/// Side padding for a box of [width], from the same size classes as the
/// shell — measured on the local box, so a pane inside a split view gets the
/// gutter of its own width rather than the window's.
double gutterFor(AppMetrics m, double width) =>
    switch (WindowSize.forWidth(width)) {
      WindowSize.compact => m.gutterCompact,
      WindowSize.medium => m.gutterMedium,
      WindowSize.expanded || WindowSize.large => m.gutterWide,
    };

/// Centres [child], caps its width and applies the page gutter.
class ContentWidth extends StatelessWidget {
  const ContentWidth({
    super.key,
    required this.child,
    this.size = ContentSize.content,
    this.top = 0,
    this.bottom = 0,
  });

  final Widget child;
  final ContentSize size;
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return LayoutBuilder(
      builder: (context, constraints) {
        final gutter = gutterFor(m, constraints.maxWidth);
        return Align(
          alignment: AlignmentDirectional.topCenter,
          // Wrap the child's height: never stretch to fill a bounded parent
          // (a bottom bar, a sheet).
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: _maxWidthFor(m, size) + gutter * 2,
            ),
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                gutter,
                top,
                gutter,
                bottom,
              ),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Sliver form of [ContentWidth]: turns the centring into side padding so a
/// sliver list keeps its laziness.
class SliverContentWidth extends StatelessWidget {
  const SliverContentWidth({
    super.key,
    required this.sliver,
    this.size = ContentSize.content,
    this.top = 0,
    this.bottom = 0,
  });

  final Widget sliver;
  final ContentSize size;
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        final gutter = gutterFor(m, width);
        final maxWidth = _maxWidthFor(m, size);
        final extra = maxWidth.isFinite
            ? ((width - gutter * 2 - maxWidth) / 2).clamp(0.0, double.infinity)
            : 0.0;
        return SliverPadding(
          padding: EdgeInsetsDirectional.fromSTEB(
            gutter + extra,
            top,
            gutter + extra,
            bottom,
          ),
          sliver: sliver,
        );
      },
    );
  }
}
