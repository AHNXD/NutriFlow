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

  /// Text scaled past this factor no longer fits side by side with its
  /// neighbours on a phone: headers stack their actions, tab bars scroll.
  static const stackTextScale = 1.3;

  static WindowSize of(BuildContext context) =>
      WindowSize.forWidth(MediaQuery.sizeOf(context).width);
}

extension WindowSizeContext on BuildContext {
  /// Window size class from the whole window — for the shell. Inside a pane,
  /// use a `LayoutBuilder` and [WindowSize.forWidth] on the local width.
  WindowSize get windowSize => Breakpoints.of(this);

  bool get isCompact => windowSize.isCompact;

  /// The user's text size is large enough that layouts should stack
  /// rather than squeeze (read from MediaQuery, never clamped).
  bool get textIsLarge =>
      MediaQuery.textScalerOf(this).scale(1) >= Breakpoints.stackTextScale;
}
