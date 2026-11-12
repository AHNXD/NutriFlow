import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'primitives.dart';
import 'tokens.dart';

export 'legacy_theme.dart';
export 'tokens.dart';

/// Builds the app's [ThemeData] for one brightness.
///
/// The [ColorScheme] is written out role by role from [AppPalette] (never
/// `ColorScheme.fromSeed`, whose per-role overrides do not propagate), so
/// Material widgets theme themselves from the same slots the app's own
/// components read. Both brightnesses carry every extension.
ThemeData buildAppTheme(Brightness brightness) {
  final p = brightness == Brightness.dark ? AppPalette.dark : AppPalette.light;
  const m = AppMetrics.standard;
  const motion = AppMotion.standardMotion;

  final scheme = ColorScheme(
    brightness: brightness,
    primary: p.accent,
    onPrimary: p.onAccent,
    primaryContainer: p.accentWeak,
    onPrimaryContainer: p.accent,
    secondary: p.accent,
    onSecondary: p.onAccent,
    secondaryContainer: p.accentWeak,
    onSecondaryContainer: p.accent,
    tertiary: p.accent,
    onTertiary: p.onAccent,
    error: p.danger,
    onError: p.onDanger,
    errorContainer: p.dangerWeak,
    onErrorContainer: p.danger,
    surface: p.surface,
    onSurface: p.ink,
    onSurfaceVariant: p.inkMuted,
    surfaceDim: p.canvas,
    surfaceBright: p.surface,
    surfaceContainerLowest: p.surface,
    surfaceContainerLow: p.surface,
    surfaceContainer: p.canvas,
    surfaceContainerHigh: p.sunken,
    surfaceContainerHighest: p.sunken,
    outline: p.border,
    outlineVariant: p.hairline,
    shadow: Primitives.black,
    scrim: p.scrim,
    inverseSurface: p.inverseSurface,
    onInverseSurface: p.onInverseSurface,
    inversePrimary: p.accentWeak,
    surfaceTint: Primitives.transparent,
  );

  final text = _textTheme(p);
  final controlShape = RoundedRectangleBorder(borderRadius: m.controlRadius);
  final buttonSize = Size(m.hitTarget, m.controlHeight);
  final buttonPadding = EdgeInsetsDirectional.symmetric(horizontal: m.s4);

  OutlineInputBorder field(Color color, double width) => OutlineInputBorder(
    borderRadius: m.controlRadius,
    borderSide: BorderSide(color: color, width: width),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: appFontFamily,
    fontFamilyFallback: appFontFallback,
    textTheme: text,
    scaffoldBackgroundColor: p.canvas,
    canvasColor: p.canvas,
    dividerColor: p.hairline,
    splashFactory: InkRipple.splashFactory,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    extensions: [p, m, motion, _numberStyles(p)],
    appBarTheme: AppBarTheme(
      backgroundColor: p.canvas,
      foregroundColor: p.ink,
      surfaceTintColor: Primitives.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
      systemOverlayStyle: brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      surfaceTintColor: Primitives.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: m.panelRadius,
        side: BorderSide(color: p.hairline, width: m.hairlineWidth),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: p.hairline,
      thickness: m.hairlineWidth,
      space: m.hairlineWidth,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      isDense: false,
      floatingLabelBehavior: FloatingLabelBehavior.never,
      contentPadding: EdgeInsetsDirectional.symmetric(
        horizontal: m.s3,
        vertical: m.s3,
      ),
      hintStyle: text.bodyLarge?.copyWith(color: p.inkMuted),
      labelStyle: text.bodyLarge?.copyWith(color: p.inkMuted),
      // Helper and error text carry instructions: 14, not the 12 meta size,
      // so Arabic stays legible.
      helperStyle: text.bodyMedium?.copyWith(color: p.inkMuted),
      errorStyle: text.bodyMedium?.copyWith(color: p.danger),
      suffixStyle: text.bodyMedium?.copyWith(color: p.inkMuted),
      prefixStyle: text.bodyMedium?.copyWith(color: p.inkMuted),
      prefixIconColor: p.inkMuted,
      suffixIconColor: p.inkMuted,
      errorMaxLines: 3,
      helperMaxLines: 3,
      border: field(p.border, m.hairlineWidth),
      enabledBorder: field(p.border, m.hairlineWidth),
      disabledBorder: field(p.hairline, m.hairlineWidth),
      focusedBorder: field(p.accent, m.focusWidth),
      errorBorder: field(p.danger, m.focusWidth),
      focusedErrorBorder: field(p.danger, m.focusWidth),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.accent,
        foregroundColor: p.onAccent,
        minimumSize: buttonSize,
        padding: buttonPadding,
        shape: controlShape,
        textStyle: text.labelLarge,
        elevation: 0,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: p.accent,
        foregroundColor: p.onAccent,
        minimumSize: buttonSize,
        padding: buttonPadding,
        shape: controlShape,
        textStyle: text.labelLarge,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.ink,
        backgroundColor: p.surface,
        minimumSize: buttonSize,
        padding: buttonPadding,
        side: BorderSide(color: p.border, width: m.hairlineWidth),
        shape: controlShape,
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.accent,
        minimumSize: buttonSize,
        padding: EdgeInsetsDirectional.symmetric(horizontal: m.s3),
        shape: controlShape,
        textStyle: text.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: p.inkMuted,
        minimumSize: Size.square(m.hitTarget),
        shape: controlShape,
        iconSize: m.iconMedium,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.accent,
      foregroundColor: p.onAccent,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      extendedTextStyle: text.labelLarge,
      shape: controlShape,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.surface,
      selectedColor: p.accentWeak,
      disabledColor: p.sunken,
      checkmarkColor: p.accent,
      side: BorderSide(color: p.hairline, width: m.hairlineWidth),
      labelStyle: text.labelMedium?.copyWith(color: p.inkMuted),
      secondaryLabelStyle: text.labelMedium?.copyWith(color: p.accent),
      padding: EdgeInsetsDirectional.symmetric(
        horizontal: m.s2,
        vertical: m.s1,
      ),
      shape: const StadiumBorder(),
      showCheckmark: false,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: p.surface,
        foregroundColor: p.ink,
        selectedBackgroundColor: p.accentWeak,
        selectedForegroundColor: p.accent,
        side: BorderSide(color: p.border, width: m.hairlineWidth),
        shape: controlShape,
        minimumSize: Size(m.hitTarget, m.controlHeight),
        textStyle: text.labelMedium,
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: p.inkMuted,
      textColor: p.ink,
      titleTextStyle: text.titleMedium,
      subtitleTextStyle: text.bodyMedium?.copyWith(color: p.inkMuted),
      minVerticalPadding: m.s2,
      contentPadding: EdgeInsetsDirectional.symmetric(horizontal: m.s4),
      shape: controlShape,
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? p.accent
            : Primitives.transparent,
      ),
      checkColor: WidgetStatePropertyAll(p.onAccent),
      side: BorderSide(color: p.border, width: m.focusWidth),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.accent : p.border,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.onAccent : p.border,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.accent : p.sunken,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.accent : p.border,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Primitives.transparent,
      indicatorColor: p.accentWeak,
      elevation: 0,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? p.accent : p.inkMuted,
          size: m.iconMedium + m.s1,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => text.labelSmall?.copyWith(
          color: s.contains(WidgetState.selected) ? p.accent : p.inkMuted,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: p.surface,
      indicatorColor: p.accentWeak,
      elevation: 0,
      selectedIconTheme: IconThemeData(
        color: p.accent,
        size: m.iconMedium + m.s1,
      ),
      unselectedIconTheme: IconThemeData(
        color: p.inkMuted,
        size: m.iconMedium + m.s1,
      ),
      selectedLabelTextStyle: text.labelMedium?.copyWith(color: p.accent),
      unselectedLabelTextStyle: text.labelMedium?.copyWith(color: p.inkMuted),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: p.accent,
      unselectedLabelColor: p.inkMuted,
      labelStyle: text.labelLarge,
      unselectedLabelStyle: text.labelLarge,
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: p.hairline,
      dividerHeight: m.hairlineWidth,
      tabAlignment: TabAlignment.start,
      indicator: UnderlineTabIndicator(
        borderSide: BorderSide(color: p.accent, width: m.focusWidth),
      ),
      overlayColor: WidgetStatePropertyAll(p.accentWeak),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Primitives.transparent,
      elevation: 0,
      shadowColor: Primitives.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: m.panelRadius,
        side: BorderSide(color: p.hairline, width: m.hairlineWidth),
      ),
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyLarge,
      barrierColor: p.scrim,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      modalBackgroundColor: p.surface,
      surfaceTintColor: Primitives.transparent,
      elevation: 0,
      modalElevation: 0,
      modalBarrierColor: p.scrim,
      showDragHandle: true,
      dragHandleColor: p.border,
      shape: RoundedRectangleBorder(borderRadius: m.sheetTopRadius),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surface,
      surfaceTintColor: Primitives.transparent,
      elevation: 2,
      shadowColor: Primitives.black,
      textStyle: text.bodyLarge,
      shape: RoundedRectangleBorder(
        borderRadius: m.controlRadius,
        side: BorderSide(color: p.hairline, width: m.hairlineWidth),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.inverseSurface,
      contentTextStyle: text.bodyMedium?.copyWith(color: p.onInverseSurface),
      actionTextColor: p.onInverseSurface,
      elevation: 0,
      shape: controlShape,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: p.inverseSurface,
        borderRadius: m.controlRadius,
      ),
      textStyle: text.bodySmall?.copyWith(color: p.onInverseSurface),
      padding: EdgeInsetsDirectional.symmetric(
        horizontal: m.s2,
        vertical: m.s1,
      ),
      waitDuration: motion.medium,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.accent,
      linearTrackColor: p.sunken,
      circularTrackColor: Primitives.transparent,
    ),
    iconTheme: IconThemeData(color: p.inkMuted, size: m.iconMedium),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.accent,
      selectionColor: p.accentWeak,
      selectionHandleColor: p.accent,
    ),
  );
}

/// Cairo throughout — the same family the PDF is set in, bundled as an asset
/// (never fetched). The fallback is the platform's Arabic UI face, used only
/// if a glyph is missing from Cairo.
const appFontFamily = 'Cairo';
const appFontFallback = ['Noto Sans Arabic', 'Geeza Pro', 'Tahoma'];

/// The one type scale: Minor Third (×1.2) on a 16 px body, three weights
/// (400 / 500 / 600), nothing under 12 px.
///
/// | role            | size | weight | height |
/// |-----------------|------|--------|--------|
/// | headlineLarge   | 33   | 600    | 1.3    |
/// | headlineMedium  | 28   | 600    | 1.35   |
/// | headlineSmall   | 23   | 600    | 1.4    | page titles
/// | titleLarge      | 19   | 600    | 1.45   | compact page titles, sheet titles
/// | titleMedium     | 16   | 500    | 1.5    | row titles, field labels
/// | titleSmall      | 14   | 500    | 1.5    | section labels
/// | bodyLarge       | 16   | 400    | 1.65   | body, field values
/// | bodyMedium      | 14   | 400    | 1.6    | secondary text
/// | bodySmall       | 12   | 400    | 1.5    | meta, helper, error
/// | labelLarge      | 16   | 500    | 1.4    | buttons, tabs
/// | labelMedium     | 14   | 500    | 1.4    | chips, segments, rail
/// | labelSmall      | 12   | 500    | 1.4    | bottom bar labels
///
/// Heading heights sit at 1.3–1.45 rather than 1.1–1.25: Cairo's line box is
/// 1.87 em and Arabic marks above and below the line clip at tighter values.
TextTheme _textTheme(AppPalette p) {
  TextStyle s(double size, FontWeight w, double h, Color c) => TextStyle(
    fontFamily: appFontFamily,
    fontFamilyFallback: appFontFallback,
    fontSize: size,
    fontWeight: w,
    height: h,
    color: c,
    letterSpacing: 0,
  );
  const r = FontWeight.w400;
  const md = FontWeight.w500;
  const sb = FontWeight.w600;
  return TextTheme(
    displayLarge: s(33, sb, 1.3, p.ink),
    displayMedium: s(33, sb, 1.3, p.ink),
    displaySmall: s(33, sb, 1.3, p.ink),
    headlineLarge: s(33, sb, 1.3, p.ink),
    headlineMedium: s(28, sb, 1.35, p.ink),
    headlineSmall: s(23, sb, 1.4, p.ink),
    titleLarge: s(19, sb, 1.45, p.ink),
    titleMedium: s(16, md, 1.5, p.ink),
    titleSmall: s(14, md, 1.5, p.inkMuted),
    bodyLarge: s(16, r, 1.65, p.ink),
    bodyMedium: s(14, r, 1.6, p.ink),
    bodySmall: s(12, r, 1.5, p.inkMuted),
    labelLarge: s(16, md, 1.4, p.ink),
    labelMedium: s(14, md, 1.4, p.ink),
    labelSmall: s(12, md, 1.4, p.inkMuted),
  );
}

AppNumberStyles _numberStyles(AppPalette p) {
  const tabular = [FontFeature.tabularFigures()];
  return AppNumberStyles(
    figure: TextStyle(
      fontFamily: appFontFamily,
      fontSize: 16,
      fontWeight: FontWeight.w500,
      height: 1.4,
      color: p.ink,
      fontFeatures: tabular,
    ),
    figureLarge: TextStyle(
      fontFamily: appFontFamily,
      fontSize: 28,
      fontWeight: FontWeight.w600,
      height: 1.25,
      color: p.ink,
      fontFeatures: tabular,
    ),
  );
}

/// Theme mode for the app. Light only until every screen has moved to the
/// semantic tokens: legacy screens still paint fixed light colours, and
/// would put light panels under dark-theme text. Switches to
/// [ThemeMode.system] when the migration finishes.
const appThemeMode = ThemeMode.light;

/// Kept so existing call sites (`AppTheme.light`) and tests compile.
abstract final class AppTheme {
  static ThemeData get light => buildAppTheme(Brightness.light);
  static ThemeData get dark => buildAppTheme(Brightness.dark);
}
