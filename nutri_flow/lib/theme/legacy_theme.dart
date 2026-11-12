import 'package:flutter/painting.dart';

import 'primitives.dart';

// Legacy static colour and size names, kept only so screens that have not
// moved to the new components yet still compile. They now point at the
// Direction B light palette, so an unmigrated screen already reads as part
// of the same product. Each name is deleted with the last screen that uses
// it; new code reads `AppPalette` / `AppMetrics` through the theme.

/// Legacy colours. Light values only — see `appThemeMode`.
abstract final class AppColors {
  // The old brand ramp collapses onto the single accent: section identity
  // by colour is gone from the new design.
  static const aqua = Primitives.blue42;
  static const sky = Primitives.blue42;
  static const blue = Primitives.blue42;
  static const navy = Primitives.blue42;
  static const indigo = Primitives.blue42;
  static const violet = Primitives.blue42;

  static const background = Primitives.slate96;
  static const surface = Primitives.white;
  static const surfaceMuted = Primitives.slate93;
  static const outline = Primitives.slate90;
  static const ink = Primitives.slate13;
  static const inkMuted = Primitives.slate42;

  static const danger = Primitives.red40;
  static const success = Primitives.green40;
  static const warning = Primitives.amber38;

  /// No gradients in the new design: these are now flat fills.
  static const brandGradient = LinearGradient(colors: [blue, blue]);
  static const blueGradient = LinearGradient(colors: [blue, blue]);
  static const violetGradient = LinearGradient(colors: [blue, blue]);
  static const gradient = brandGradient;
}

abstract final class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

abstract final class AppRadius {
  static const control = 10.0;
  static const card = 14.0;
  static const sheet = 20.0;
  static const pill = 999.0;
}
