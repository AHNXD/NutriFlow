import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import 'primitives.dart';

/// Tier 2 — semantic colour slots. Widgets read these, never [Primitives].
///
/// Surfaces follow the elevation ladder: [canvas] (L0, ~60% of the screen),
/// [surface] (L1 panels and lists, one neutral step up), [sunken] (inset
/// fills such as a selected row's background or a table header), and
/// floating layers (sheets, menus) that reuse [surface] plus a shadow.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.canvas,
    required this.surface,
    required this.sunken,
    required this.ink,
    required this.inkMuted,
    required this.hairline,
    required this.border,
    required this.accent,
    required this.onAccent,
    required this.accentWeak,
    required this.danger,
    required this.onDanger,
    required this.dangerWeak,
    required this.warning,
    required this.warningWeak,
    required this.success,
    required this.successWeak,
    required this.scrim,
    required this.inverseSurface,
    required this.onInverseSurface,
    required this.shadowSoft,
    required this.shadowFloat,
    required this.shadowOverlay,
  });

  /// L0 — the page background.
  final Color canvas;

  /// L1 — panels, lists, fields, sheets.
  final Color surface;

  /// An inset fill one step off [surface]: selected rows, header strips.
  final Color sunken;

  /// Primary text and icons.
  final Color ink;

  /// Secondary text, units, metadata. AA on every surface.
  final Color inkMuted;

  /// Decorative separators (row dividers, panel frames). Not a control edge.
  final Color hairline;

  /// The edge of an interactive control (text field, outlined button). ≥3:1.
  final Color border;

  /// The one accent: primary buttons, links, focus, the active destination.
  final Color accent;
  final Color onAccent;

  /// A pale accent fill for selected states; text on it uses [accent].
  final Color accentWeak;

  final Color danger;
  final Color onDanger;
  final Color dangerWeak;
  final Color warning;
  final Color warningWeak;
  final Color success;
  final Color successWeak;

  /// Behind sheets and dialogs.
  final Color scrim;

  /// Snack bars and tooltips.
  final Color inverseSurface;
  final Color onInverseSurface;

  /// L1 lift. Empty in dark mode: depth there comes from the surface step
  /// and the hairline, never from a glow.
  final List<BoxShadow> shadowSoft;

  /// L2 — menus and popovers.
  final List<BoxShadow> shadowFloat;

  /// L3 — sheets and dialogs.
  final List<BoxShadow> shadowOverlay;

  static AppPalette of(BuildContext context) {
    final ext = Theme.of(context).extension<AppPalette>();
    assert(
      ext != null,
      'AppPalette missing. Build ThemeData via buildAppTheme().',
    );
    return ext!;
  }

  static const light = AppPalette(
    canvas: Primitives.slate96,
    surface: Primitives.white,
    sunken: Primitives.slate93,
    ink: Primitives.slate13,
    inkMuted: Primitives.slate42,
    hairline: Primitives.slate90,
    border: Primitives.slate57,
    accent: Primitives.blue42,
    onAccent: Primitives.white,
    accentWeak: Primitives.blue94,
    danger: Primitives.red40,
    onDanger: Primitives.white,
    dangerWeak: Primitives.red95,
    warning: Primitives.amber38,
    warningWeak: Primitives.amber95,
    success: Primitives.green40,
    successWeak: Primitives.green95,
    scrim: Color(0x5915202B), // ink at 35%
    inverseSurface: Primitives.slate13,
    onInverseSurface: Primitives.white,
    shadowSoft: [
      BoxShadow(color: Color(0x0A15202B), blurRadius: 2, offset: Offset(0, 1)),
    ],
    shadowFloat: [
      BoxShadow(color: Color(0x0F15202B), blurRadius: 12, offset: Offset(0, 4)),
    ],
    shadowOverlay: [
      BoxShadow(color: Color(0x1415202B), blurRadius: 24, offset: Offset(0, 8)),
    ],
  );

  static const dark = AppPalette(
    canvas: Primitives.night07,
    surface: Primitives.night12,
    sunken: Primitives.night16,
    ink: Primitives.night92,
    inkMuted: Primitives.night68,
    hairline: Primitives.night21,
    border: Primitives.night47,
    accent: Primitives.blue70,
    onAccent: Primitives.blue10,
    accentWeak: Primitives.blue17,
    danger: Primitives.red70,
    onDanger: Primitives.red18,
    dangerWeak: Primitives.red18,
    warning: Primitives.amber72,
    warningWeak: Primitives.amber18,
    success: Primitives.green74,
    successWeak: Primitives.green17,
    scrim: Color(0x99000000), // black at 60%
    inverseSurface: Primitives.night92,
    onInverseSurface: Primitives.night07,
    shadowSoft: [],
    shadowFloat: [
      BoxShadow(color: Color(0x40000000), blurRadius: 12, offset: Offset(0, 4)),
    ],
    shadowOverlay: [
      BoxShadow(color: Color(0x52000000), blurRadius: 24, offset: Offset(0, 8)),
    ],
  );

  @override
  AppPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? sunken,
    Color? ink,
    Color? inkMuted,
    Color? hairline,
    Color? border,
    Color? accent,
    Color? onAccent,
    Color? accentWeak,
    Color? danger,
    Color? onDanger,
    Color? dangerWeak,
    Color? warning,
    Color? warningWeak,
    Color? success,
    Color? successWeak,
    Color? scrim,
    Color? inverseSurface,
    Color? onInverseSurface,
    List<BoxShadow>? shadowSoft,
    List<BoxShadow>? shadowFloat,
    List<BoxShadow>? shadowOverlay,
  }) {
    return AppPalette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      sunken: sunken ?? this.sunken,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      hairline: hairline ?? this.hairline,
      border: border ?? this.border,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentWeak: accentWeak ?? this.accentWeak,
      danger: danger ?? this.danger,
      onDanger: onDanger ?? this.onDanger,
      dangerWeak: dangerWeak ?? this.dangerWeak,
      warning: warning ?? this.warning,
      warningWeak: warningWeak ?? this.warningWeak,
      success: success ?? this.success,
      successWeak: successWeak ?? this.successWeak,
      scrim: scrim ?? this.scrim,
      inverseSurface: inverseSurface ?? this.inverseSurface,
      onInverseSurface: onInverseSurface ?? this.onInverseSurface,
      shadowSoft: shadowSoft ?? this.shadowSoft,
      shadowFloat: shadowFloat ?? this.shadowFloat,
      shadowOverlay: shadowOverlay ?? this.shadowOverlay,
    );
  }

  /// Every colour interpolates; shadow lists interpolate pairwise.
  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    List<BoxShadow> s(List<BoxShadow> a, List<BoxShadow> b) =>
        BoxShadow.lerpList(a, b, t) ?? const [];
    return AppPalette(
      canvas: c(canvas, other.canvas),
      surface: c(surface, other.surface),
      sunken: c(sunken, other.sunken),
      ink: c(ink, other.ink),
      inkMuted: c(inkMuted, other.inkMuted),
      hairline: c(hairline, other.hairline),
      border: c(border, other.border),
      accent: c(accent, other.accent),
      onAccent: c(onAccent, other.onAccent),
      accentWeak: c(accentWeak, other.accentWeak),
      danger: c(danger, other.danger),
      onDanger: c(onDanger, other.onDanger),
      dangerWeak: c(dangerWeak, other.dangerWeak),
      warning: c(warning, other.warning),
      warningWeak: c(warningWeak, other.warningWeak),
      success: c(success, other.success),
      successWeak: c(successWeak, other.successWeak),
      scrim: c(scrim, other.scrim),
      inverseSurface: c(inverseSurface, other.inverseSurface),
      onInverseSurface: c(onInverseSurface, other.onInverseSurface),
      shadowSoft: s(shadowSoft, other.shadowSoft),
      shadowFloat: s(shadowFloat, other.shadowFloat),
      shadowOverlay: s(shadowOverlay, other.shadowOverlay),
    );
  }
}

/// Sizes: the one spacing scale, corner radii, control and row heights, and
/// the structural widths the layouts are built from.
///
/// Spacing is a 4/8 grid: [s1]…[s12] are 4, 8, 12, 16, 24, 32, 48. Use the
/// small steps inside a component and the large ones between sections.
@immutable
class AppMetrics extends ThemeExtension<AppMetrics> {
  const AppMetrics({
    required this.s1,
    required this.s2,
    required this.s3,
    required this.s4,
    required this.s6,
    required this.s8,
    required this.s12,
    required this.radiusControl,
    required this.radiusPanel,
    required this.radiusSheet,
    required this.hairlineWidth,
    required this.focusWidth,
    required this.controlHeight,
    required this.rowMinHeight,
    required this.hitTarget,
    required this.iconSmall,
    required this.iconMedium,
    required this.avatar,
    required this.thumb,
    required this.gutterCompact,
    required this.gutterMedium,
    required this.gutterWide,
    required this.contentMaxWidth,
    required this.formMaxWidth,
    required this.proseMaxWidth,
    required this.sheetWidth,
    required this.listPaneWidth,
    required this.sectionNavWidth,
    required this.sidePanelWidth,
    required this.emptyStateMaxWidth,
  });

  final double s1;
  final double s2;
  final double s3;
  final double s4;
  final double s6;
  final double s8;
  final double s12;

  /// Fields, buttons, chips (when not pills), menus.
  final double radiusControl;

  /// Panels and lists.
  final double radiusPanel;

  /// The top corners of a bottom sheet, the leading corners of a side sheet.
  final double radiusSheet;

  final double hairlineWidth;

  /// Focused field border.
  final double focusWidth;

  /// Buttons and single-line fields.
  final double controlHeight;

  /// A list row's minimum height. Rows grow with text scale; never fixed.
  final double rowMinHeight;

  /// Minimum tap area for any interactive element (WCAG AAA).
  final double hitTarget;

  final double iconSmall;
  final double iconMedium;
  final double avatar;
  final double thumb;

  final double gutterCompact;
  final double gutterMedium;
  final double gutterWide;

  /// Lists and records stop growing past this.
  final double contentMaxWidth;

  /// Form pages: one narrow column.
  final double formMaxWidth;

  /// Running text.
  final double proseMaxWidth;

  /// Side sheets on medium and wider windows.
  final double sheetWidth;

  /// The list column of a two-pane layout (e.g. the plan's days).
  final double listPaneWidth;

  /// The banks' section list on medium and wider windows.
  final double sectionNavWidth;

  /// A fixed side panel next to flexible content (e.g. the PDF style panel).
  final double sidePanelWidth;

  final double emptyStateMaxWidth;

  static AppMetrics of(BuildContext context) {
    final ext = Theme.of(context).extension<AppMetrics>();
    assert(
      ext != null,
      'AppMetrics missing. Build ThemeData via buildAppTheme().',
    );
    return ext!;
  }

  static const standard = AppMetrics(
    s1: 4,
    s2: 8,
    s3: 12,
    s4: 16,
    s6: 24,
    s8: 32,
    s12: 48,
    radiusControl: 10,
    radiusPanel: 14,
    radiusSheet: 20,
    hairlineWidth: 1,
    focusWidth: 2,
    controlHeight: 48,
    rowMinHeight: 56,
    hitTarget: 48,
    iconSmall: 16,
    iconMedium: 20,
    avatar: 40,
    thumb: 48,
    gutterCompact: 16,
    gutterMedium: 24,
    gutterWide: 32,
    contentMaxWidth: 960,
    formMaxWidth: 640,
    proseMaxWidth: 680,
    sheetWidth: 440,
    listPaneWidth: 280,
    sectionNavWidth: 240,
    sidePanelWidth: 360,
    emptyStateMaxWidth: 360,
  );

  @override
  AppMetrics copyWith({
    double? s1,
    double? s2,
    double? s3,
    double? s4,
    double? s6,
    double? s8,
    double? s12,
    double? radiusControl,
    double? radiusPanel,
    double? radiusSheet,
    double? hairlineWidth,
    double? focusWidth,
    double? controlHeight,
    double? rowMinHeight,
    double? hitTarget,
    double? iconSmall,
    double? iconMedium,
    double? avatar,
    double? thumb,
    double? gutterCompact,
    double? gutterMedium,
    double? gutterWide,
    double? contentMaxWidth,
    double? formMaxWidth,
    double? proseMaxWidth,
    double? sheetWidth,
    double? listPaneWidth,
    double? sectionNavWidth,
    double? sidePanelWidth,
    double? emptyStateMaxWidth,
  }) {
    return AppMetrics(
      s1: s1 ?? this.s1,
      s2: s2 ?? this.s2,
      s3: s3 ?? this.s3,
      s4: s4 ?? this.s4,
      s6: s6 ?? this.s6,
      s8: s8 ?? this.s8,
      s12: s12 ?? this.s12,
      radiusControl: radiusControl ?? this.radiusControl,
      radiusPanel: radiusPanel ?? this.radiusPanel,
      radiusSheet: radiusSheet ?? this.radiusSheet,
      hairlineWidth: hairlineWidth ?? this.hairlineWidth,
      focusWidth: focusWidth ?? this.focusWidth,
      controlHeight: controlHeight ?? this.controlHeight,
      rowMinHeight: rowMinHeight ?? this.rowMinHeight,
      hitTarget: hitTarget ?? this.hitTarget,
      iconSmall: iconSmall ?? this.iconSmall,
      iconMedium: iconMedium ?? this.iconMedium,
      avatar: avatar ?? this.avatar,
      thumb: thumb ?? this.thumb,
      gutterCompact: gutterCompact ?? this.gutterCompact,
      gutterMedium: gutterMedium ?? this.gutterMedium,
      gutterWide: gutterWide ?? this.gutterWide,
      contentMaxWidth: contentMaxWidth ?? this.contentMaxWidth,
      formMaxWidth: formMaxWidth ?? this.formMaxWidth,
      proseMaxWidth: proseMaxWidth ?? this.proseMaxWidth,
      sheetWidth: sheetWidth ?? this.sheetWidth,
      listPaneWidth: listPaneWidth ?? this.listPaneWidth,
      sectionNavWidth: sectionNavWidth ?? this.sectionNavWidth,
      sidePanelWidth: sidePanelWidth ?? this.sidePanelWidth,
      emptyStateMaxWidth: emptyStateMaxWidth ?? this.emptyStateMaxWidth,
    );
  }

  @override
  AppMetrics lerp(covariant AppMetrics? other, double t) {
    if (other == null) return this;
    double d(double a, double b) => lerpDouble(a, b, t)!;
    return AppMetrics(
      s1: d(s1, other.s1),
      s2: d(s2, other.s2),
      s3: d(s3, other.s3),
      s4: d(s4, other.s4),
      s6: d(s6, other.s6),
      s8: d(s8, other.s8),
      s12: d(s12, other.s12),
      radiusControl: d(radiusControl, other.radiusControl),
      radiusPanel: d(radiusPanel, other.radiusPanel),
      radiusSheet: d(radiusSheet, other.radiusSheet),
      hairlineWidth: d(hairlineWidth, other.hairlineWidth),
      focusWidth: d(focusWidth, other.focusWidth),
      controlHeight: d(controlHeight, other.controlHeight),
      rowMinHeight: d(rowMinHeight, other.rowMinHeight),
      hitTarget: d(hitTarget, other.hitTarget),
      iconSmall: d(iconSmall, other.iconSmall),
      iconMedium: d(iconMedium, other.iconMedium),
      avatar: d(avatar, other.avatar),
      thumb: d(thumb, other.thumb),
      gutterCompact: d(gutterCompact, other.gutterCompact),
      gutterMedium: d(gutterMedium, other.gutterMedium),
      gutterWide: d(gutterWide, other.gutterWide),
      contentMaxWidth: d(contentMaxWidth, other.contentMaxWidth),
      formMaxWidth: d(formMaxWidth, other.formMaxWidth),
      proseMaxWidth: d(proseMaxWidth, other.proseMaxWidth),
      sheetWidth: d(sheetWidth, other.sheetWidth),
      listPaneWidth: d(listPaneWidth, other.listPaneWidth),
      sectionNavWidth: d(sectionNavWidth, other.sectionNavWidth),
      sidePanelWidth: d(sidePanelWidth, other.sidePanelWidth),
      emptyStateMaxWidth: d(emptyStateMaxWidth, other.emptyStateMaxWidth),
    );
  }

  /// Corner radii as ready-made [BorderRadius] values, so components ask for
  /// a silhouette rather than building one from a number.
  BorderRadius get controlRadius => BorderRadius.circular(radiusControl);
  BorderRadius get panelRadius => BorderRadius.circular(radiusPanel);
  BorderRadius get sheetTopRadius =>
      BorderRadius.vertical(top: Radius.circular(radiusSheet));

  /// Side sheets open from the trailing edge, so their rounded corners face
  /// the leading side.
  BorderRadiusDirectional get sideSheetRadius =>
      BorderRadiusDirectional.horizontal(start: Radius.circular(radiusSheet));

  StadiumBorder get pill => const StadiumBorder();
}

/// Durations and curves. Every animation reads these through
/// [resolveMotion], which collapses to zero when the OS asks for reduced
/// motion — never a shorter or softer version.
@immutable
class AppMotion extends ThemeExtension<AppMotion> {
  const AppMotion({
    required this.short,
    required this.medium,
    required this.long,
    required this.standard,
    required this.enter,
    required this.exit,
  });

  /// State changes on one control (a checkbox, a chip).
  final Duration short;

  /// Content swaps inside a screen (a panel expanding, a list updating).
  final Duration medium;

  /// Surfaces entering (sheets, routes).
  final Duration long;

  final Curve standard;
  final Curve enter;
  final Curve exit;

  static AppMotion of(BuildContext context) {
    final ext = Theme.of(context).extension<AppMotion>();
    assert(
      ext != null,
      'AppMotion missing. Build ThemeData via buildAppTheme().',
    );
    return ext!;
  }

  static const standardMotion = AppMotion(
    short: Duration(milliseconds: 120),
    medium: Duration(milliseconds: 200),
    long: Duration(milliseconds: 280),
    standard: Curves.easeInOutCubic,
    enter: Curves.easeOutCubic,
    exit: Curves.easeInCubic,
  );

  @override
  AppMotion copyWith({
    Duration? short,
    Duration? medium,
    Duration? long,
    Curve? standard,
    Curve? enter,
    Curve? exit,
  }) {
    return AppMotion(
      short: short ?? this.short,
      medium: medium ?? this.medium,
      long: long ?? this.long,
      standard: standard ?? this.standard,
      enter: enter ?? this.enter,
      exit: exit ?? this.exit,
    );
  }

  @override
  AppMotion lerp(covariant AppMotion? other, double t) {
    if (other == null) return this;
    Duration d(Duration a, Duration b) => Duration(
      microseconds: lerpDouble(a.inMicroseconds, b.inMicroseconds, t)!.round(),
    );
    // Curves cannot interpolate; snap at the midpoint.
    final snap = t < 0.5 ? this : other;
    return AppMotion(
      short: d(short, other.short),
      medium: d(medium, other.medium),
      long: d(long, other.long),
      standard: snap.standard,
      enter: snap.enter,
      exit: snap.exit,
    );
  }
}

/// The single question a widget asks before animating.
Duration resolveMotion(BuildContext context, Duration full) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : full;

/// Type roles beyond Material's [TextTheme]: numbers that must line up.
///
/// Cairo's Western digits are equal-width by default; the tabular feature is
/// still requested so a future face change cannot silently break columns.
@immutable
class AppNumberStyles extends ThemeExtension<AppNumberStyles> {
  const AppNumberStyles({required this.figure, required this.figureLarge});

  /// A value in a row or a result line (16 / 500).
  final TextStyle figure;

  /// The one headline number on a screen, e.g. the calorie target (28 / 600).
  final TextStyle figureLarge;

  static AppNumberStyles of(BuildContext context) {
    final ext = Theme.of(context).extension<AppNumberStyles>();
    assert(
      ext != null,
      'AppNumberStyles missing. Build ThemeData via buildAppTheme().',
    );
    return ext!;
  }

  @override
  AppNumberStyles copyWith({TextStyle? figure, TextStyle? figureLarge}) =>
      AppNumberStyles(
        figure: figure ?? this.figure,
        figureLarge: figureLarge ?? this.figureLarge,
      );

  @override
  AppNumberStyles lerp(covariant AppNumberStyles? other, double t) {
    if (other == null) return this;
    return AppNumberStyles(
      figure: TextStyle.lerp(figure, other.figure, t)!,
      figureLarge: TextStyle.lerp(figureLarge, other.figureLarge, t)!,
    );
  }
}

/// Convenience readers, so widgets write `context.palette.accent` rather
/// than `AppPalette.of(context).accent`.
extension AppTokensContext on BuildContext {
  AppPalette get palette => AppPalette.of(this);
  AppMetrics get metrics => AppMetrics.of(this);
  AppMotion get motion => AppMotion.of(this);
  AppNumberStyles get numbers => AppNumberStyles.of(this);
  TextTheme get text => Theme.of(this).textTheme;
}
