import 'package:flutter/widgets.dart';

/// Material 3 window size classes — the one breakpoint vocabulary in the
/// app. Layout decisions branch on these, never on the platform.
///
/// | class    | width      | typical device                       |
/// |----------|------------|--------------------------------------|
/// | compact  | < 600      | phone portrait                       |
/// | medium   | 600 – 839  | tablet portrait, phone landscape     |
/// | expanded | 840 – 1199 | tablet landscape, small laptop       |
/// | large    | ≥ 1200     | laptop and desktop                   |
enum WindowSize {
  compact,
  medium,
  expanded,
  large;

  bool get isCompact => this == WindowSize.compact;

  /// Navigation moves from the bottom bar to a rail.
  bool get hasRail => this != WindowSize.compact;

  /// Wide enough to show a list and its detail side by side.
  bool get canShowTwoPanes => index >= WindowSize.expanded.index;

  /// The rail shows its labels beside the icons.
  bool get hasExtendedRail => this == WindowSize.large;

  static WindowSize forWidth(double width) {
    if (width >= Breakpoints.large) return WindowSize.large;
    if (width >= Breakpoints.expanded) return WindowSize.expanded;
    if (width >= Breakpoints.medium) return WindowSize.medium;
    return WindowSize.compact;
  }
}

abstract final class Breakpoints {
  static const medium = 600.0;
  static const expanded = 840.0;
  static const large = 1200.0;

  // Kept for screens that have not moved to the new components yet
  // (`PageBody`, `SliverPageBody`). New code reads `AppMetrics` instead.
  static const maxContentWidth = 960.0;
  static const maxFormWidth = 640.0;

  static WindowSize of(BuildContext context) =>
      WindowSize.forWidth(MediaQuery.sizeOf(context).width);
}

extension WindowSizeContext on BuildContext {
  /// Window size class from the whole window — for the shell. Inside a pane,
  /// use a `LayoutBuilder` and [WindowSize.forWidth] on the local width.
  WindowSize get windowSize => Breakpoints.of(this);

  bool get isCompact => windowSize.isCompact;

  /// True on tablet landscape and wider.
  bool get isExpanded => windowSize.canShowTwoPanes;

  /// Page side padding for the current window.
  double get gutter => switch (windowSize) {
    WindowSize.compact => 16,
    WindowSize.medium => 24,
    WindowSize.expanded || WindowSize.large => 32,
  };

  /// Column count for a grid of card-sized tiles. Legacy screens only.
  int gridColumns({int compact = 2, int medium = 3, int expanded = 4}) =>
      switch (windowSize) {
        WindowSize.compact => compact,
        WindowSize.medium => medium,
        WindowSize.expanded || WindowSize.large => expanded,
      };
}
