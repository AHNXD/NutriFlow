import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import 'ink_palettes.dart';
import 'ink_tokens.dart';

/// Material's own widgets (text fields, switches, sliders, snackbars,
/// sheets) themed from the Fresh Ink slots, so they need no per-widget
/// patching. No elevation anywhere: depth comes from surface contrast.
ThemeData buildInkTheme(
  Brightness brightness, {
  InkPalette palette = InkPalette.ocean,
}) {
  final c = inkColorsFor(palette, brightness);
  final t = InkType.forInk(c.ink);
  final space = InkSpace.forColors(c, brightness);
  const motion = InkMotion();

  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.primary,
    onPrimary: c.onPrimary,
    primaryContainer: c.brand,
    onPrimaryContainer: c.onBrand,
    secondary: c.brand,
    onSecondary: c.onBrand,
    tertiary: c.accent,
    onTertiary: c.onAccent,
    error: c.danger,
    onError: c.onDanger,
    surface: c.surface,
    onSurface: c.ink,
    onSurfaceVariant: c.inkMuted,
    surfaceContainerLowest: c.surface,
    surfaceContainerLow: c.surface,
    surfaceContainer: c.surface,
    surfaceContainerHigh: c.sunken,
    surfaceContainerHighest: c.sunken,
    outline: c.hairline,
    outlineVariant: c.hairline,
    inverseSurface: c.inverse,
    onInverseSurface: c.onInverse,
    inversePrimary: c.accent,
    shadow: c.shadow,
    scrim: c.scrim,
    surfaceTint: c.surface,
  );

  final textTheme = TextTheme(
    displayLarge: t.hero,
    displayMedium: t.hero,
    displaySmall: t.title,
    headlineLarge: t.title,
    headlineMedium: t.title,
    headlineSmall: t.section,
    titleLarge: t.section,
    titleMedium: t.bodyStrong,
    titleSmall: t.captionStrong,
    bodyLarge: t.body,
    bodyMedium: t.body,
    bodySmall: t.caption.copyWith(color: c.inkMuted),
    labelLarge: t.button,
    labelMedium: t.captionStrong,
    labelSmall: t.caption,
  );

  OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
    borderRadius: InkSpace.cardRadius,
    borderSide: width == 0
        ? BorderSide.none
        : BorderSide(color: color, width: width),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.canvas,
    canvasColor: c.canvas,
    fontFamily: InkFonts.body,
    fontFamilyFallback: InkFonts.bodyFallback,
    textTheme: textTheme,
    splashFactory: InkRipple.splashFactory,
    splashColor: c.pressed,
    highlightColor: c.pressed,
    hoverColor: c.pressed,
    focusColor: c.pressed,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    dividerTheme: DividerThemeData(color: c.hairline, thickness: 1, space: 1),
    iconTheme: IconThemeData(color: c.ink, size: InkSpace.iconSize),
    appBarTheme: AppBarTheme(
      backgroundColor: c.canvas,
      foregroundColor: c.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: c.canvas,
      titleTextStyle: t.section,
    ),
    cardTheme: CardThemeData(
      color: c.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: const RoundedRectangleBorder(borderRadius: InkSpace.cardRadius),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      modalBackgroundColor: c.surface,
      elevation: 0,
      modalElevation: 0,
      surfaceTintColor: c.surface,
      shape: const RoundedRectangleBorder(borderRadius: InkSpace.sheetRadius),
      showDragHandle: true,
      dragHandleColor: c.hairline,
      dragHandleSize: const Size(40, 5),
      clipBehavior: Clip.antiAlias,
      modalBarrierColor: c.scrim.withValues(alpha: 0.45),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      elevation: 0,
      surfaceTintColor: c.surface,
      shape: const RoundedRectangleBorder(borderRadius: InkSpace.tileRadius),
      titleTextStyle: t.section,
      contentTextStyle: t.body.copyWith(color: c.inkMuted),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.sunken,
      hintStyle: t.body.copyWith(color: c.inkMuted),
      labelStyle: t.body.copyWith(color: c.inkMuted),
      floatingLabelStyle: t.captionStrong.copyWith(color: c.ink),
      helperStyle: t.caption.copyWith(color: c.inkMuted),
      errorStyle: t.caption.copyWith(color: c.dangerText),
      contentPadding: const EdgeInsetsDirectional.symmetric(
        horizontal: InkSpace.s4,
        vertical: InkSpace.s4,
      ),
      border: border(c.hairline, 0),
      enabledBorder: border(c.hairline, 0),
      focusedBorder: border(c.ink, 2),
      errorBorder: border(c.dangerText, 1.5),
      focusedErrorBorder: border(c.dangerText, 2),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.ink,
      selectionColor: c.progress.withValues(alpha: 0.3),
      selectionHandleColor: c.progress,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.inverse,
      contentTextStyle: t.body.copyWith(color: c.onInverse),
      actionTextColor: c.accent,
      elevation: 0,
      shape: const RoundedRectangleBorder(borderRadius: InkSpace.cardRadius),
      // Symmetric, so the physical form is direction-safe.
      insetPadding: const EdgeInsets.fromLTRB(
        InkSpace.gutter,
        0,
        InkSpace.gutter,
        InkSpace.s4,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.onPrimary : c.inkMuted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.primary : c.sunken,
      ),
      // Off is an outlined track with an ink thumb: plainly "off", not
      // "disabled".
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.primary : c.inkMuted,
      ),
      trackOutlineWidth: const WidgetStatePropertyAll(1.5),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.primary : null,
      ),
      checkColor: WidgetStatePropertyAll(c.onPrimary),
      side: BorderSide(color: c.inkMuted, width: 1.75),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(6)),
      ),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.primary : c.inkMuted,
      ),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: c.progress,
      inactiveTrackColor: c.sunken,
      thumbColor: c.progress,
      overlayColor: c.progress.withValues(alpha: 0.12),
      trackHeight: 8,
      valueIndicatorColor: c.inverse,
      valueIndicatorTextStyle: t.numberSmall.copyWith(color: c.onInverse),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.progress,
      linearTrackColor: c.sunken,
      circularTrackColor: c.sunken,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: c.inverse,
        borderRadius: InkSpace.innerRadius,
      ),
      textStyle: t.caption.copyWith(color: c.onInverse),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      },
    ),
    extensions: [c, t, space, motion],
  );
}
