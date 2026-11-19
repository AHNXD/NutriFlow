import 'dart:ui' show FontFeature, lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

/// Tier 2 of "Fresh Ink": semantic slots, named by role. Widgets read only
/// these, through `context.ink`, `context.type`, `context.space` and
/// `context.motion`.

/// Colour roles.
@immutable
class InkColors extends ThemeExtension<InkColors> {
  const InkColors({
    required this.canvas,
    required this.surface,
    required this.sunken,
    required this.hairline,
    required this.ink,
    required this.inkMuted,
    required this.brand,
    required this.brandDeep,
    required this.onBrand,
    required this.onBrandMuted,
    required this.onBrandAccent,
    required this.companion,
    required this.onCompanion,
    required this.accent,
    required this.onAccent,
    required this.primary,
    required this.onPrimary,
    required this.progress,
    required this.inverse,
    required this.onInverse,
    required this.onInverseMuted,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.fiber,
    required this.proteinText,
    required this.carbsText,
    required this.fatText,
    required this.fiberText,
    required this.danger,
    required this.onDanger,
    required this.dangerText,
    required this.shadow,
    required this.scrim,
    required this.selected,
    required this.onSelected,
    required this.selectedMark,
    required this.pressed,
    required this.disabled,
    required this.onDisabled,
  });

  /// Page background: warm paper / deep ink.
  final Color canvas;

  /// Cards, sheets, rows.
  final Color surface;

  /// Inputs, tracks and skeletons: one step below [surface].
  final Color sunken;
  final Color hairline;
  final Color ink;
  final Color inkMuted;

  /// Hero tiles and brand cards: the companion (Forest) in both modes.
  /// A fill only: never an icon or text colour on [canvas] or [surface]
  /// (2.95:1 on the dark surface). A brand-coloured mark on a surface is
  /// [primary]. test/theme/brand_usage_test.dart enforces this.
  final Color brand;

  /// Foot of the hero tile's one permitted gradient.
  final Color brandDeep;
  final Color onBrand;
  final Color onBrandMuted;

  /// Key numbers on brand tiles: the accent hue where it reaches 4.5:1 on
  /// the brand, otherwise [onBrand].
  final Color onBrandAccent;

  /// The brand's companion colour, Forest (tool/palette_seeds.json), the
  /// same value in both modes. It carries the brand on light grounds,
  /// where the green is too faint (1.7:1 on paper): the logo, light-mode
  /// primary buttons, brand tiles, the app icon and the PDF header. In dark
  /// mode it is a secondary fill. Like [brand], a fill only, never a
  /// foreground on [canvas] or [surface].
  final Color companion;

  /// Text and the logo mark on [companion] (white).
  final Color onCompanion;

  /// The brand green, the brand's primary colour, never moved by the
  /// generator. Never text or the logo on a light ground: in light mode a
  /// secondary fill with [onAccent] (ink) text, or a detail on [brand],
  /// [inverse] or a dark [surface]; in dark mode the primary action.
  final Color accent;
  final Color onAccent;

  /// Primary button fill: the companion on paper, the green on night.
  final Color primary;
  final Color onPrimary;

  /// Progress fills on [surface]: the companion in light, the green in dark.
  final Color progress;

  /// The always-dark floating chrome (nav, totals bar, snackbars).
  final Color inverse;
  final Color onInverse;
  final Color onInverseMuted;

  final Color protein;
  final Color carbs;
  final Color fat;
  final Color fiber;
  final Color proteinText;
  final Color carbsText;
  final Color fatText;
  final Color fiberText;

  final Color danger;
  final Color onDanger;
  final Color dangerText;
  final Color shadow;
  final Color scrim;

  /// Selected chips, segments and day pills: the opposite of the page —
  /// ink on paper, paper on ink. The accent stays reserved for numbers and
  /// the primary action.
  final Color selected;
  final Color onSelected;

  /// The check mark inside a selected chip.
  final Color selectedMark;

  /// Pressed-state overlay (ink or paper at low alpha).
  final Color pressed;

  /// Disabled controls: fill and label (the label keeps 4.5:1).
  final Color disabled;
  final Color onDisabled;

  static InkColors of(BuildContext context) {
    final ext = Theme.of(context).extension<InkColors>();
    assert(
      ext != null,
      'InkColors missing: build ThemeData with buildInkTheme().',
    );
    return ext!;
  }

  @override
  InkColors copyWith({Color? canvas, Color? surface, Color? ink}) => InkColors(
    canvas: canvas ?? this.canvas,
    surface: surface ?? this.surface,
    sunken: sunken,
    hairline: hairline,
    ink: ink ?? this.ink,
    inkMuted: inkMuted,
    brand: brand,
    brandDeep: brandDeep,
    onBrand: onBrand,
    onBrandMuted: onBrandMuted,
    onBrandAccent: onBrandAccent,
    companion: companion,
    onCompanion: onCompanion,
    accent: accent,
    onAccent: onAccent,
    primary: primary,
    onPrimary: onPrimary,
    progress: progress,
    inverse: inverse,
    onInverse: onInverse,
    onInverseMuted: onInverseMuted,
    protein: protein,
    carbs: carbs,
    fat: fat,
    fiber: fiber,
    proteinText: proteinText,
    carbsText: carbsText,
    fatText: fatText,
    fiberText: fiberText,
    danger: danger,
    onDanger: onDanger,
    dangerText: dangerText,
    shadow: shadow,
    scrim: scrim,
    selected: selected,
    onSelected: onSelected,
    selectedMark: selectedMark,
    pressed: pressed,
    disabled: disabled,
    onDisabled: onDisabled,
  );

  @override
  InkColors lerp(InkColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return InkColors(
      canvas: l(canvas, other.canvas),
      surface: l(surface, other.surface),
      sunken: l(sunken, other.sunken),
      hairline: l(hairline, other.hairline),
      ink: l(ink, other.ink),
      inkMuted: l(inkMuted, other.inkMuted),
      brand: l(brand, other.brand),
      brandDeep: l(brandDeep, other.brandDeep),
      onBrand: l(onBrand, other.onBrand),
      onBrandMuted: l(onBrandMuted, other.onBrandMuted),
      onBrandAccent: l(onBrandAccent, other.onBrandAccent),
      companion: l(companion, other.companion),
      onCompanion: l(onCompanion, other.onCompanion),
      accent: l(accent, other.accent),
      onAccent: l(onAccent, other.onAccent),
      primary: l(primary, other.primary),
      onPrimary: l(onPrimary, other.onPrimary),
      progress: l(progress, other.progress),
      inverse: l(inverse, other.inverse),
      onInverse: l(onInverse, other.onInverse),
      onInverseMuted: l(onInverseMuted, other.onInverseMuted),
      protein: l(protein, other.protein),
      carbs: l(carbs, other.carbs),
      fat: l(fat, other.fat),
      fiber: l(fiber, other.fiber),
      proteinText: l(proteinText, other.proteinText),
      carbsText: l(carbsText, other.carbsText),
      fatText: l(fatText, other.fatText),
      fiberText: l(fiberText, other.fiberText),
      danger: l(danger, other.danger),
      onDanger: l(onDanger, other.onDanger),
      dangerText: l(dangerText, other.dangerText),
      shadow: l(shadow, other.shadow),
      scrim: l(scrim, other.scrim),
      selected: l(selected, other.selected),
      onSelected: l(onSelected, other.onSelected),
      selectedMark: l(selectedMark, other.selectedMark),
      pressed: l(pressed, other.pressed),
      disabled: l(disabled, other.disabled),
      onDisabled: l(onDisabled, other.onDisabled),
    );
  }
}

/// Font families. Display and every number: Alexandria. Body: IBM Plex
/// Sans Arabic. Each falls back to the other, so no glyph ever drops to a
/// system face.
abstract final class InkFonts {
  static const display = 'Alexandria';
  static const body = 'IBMPlexSansArabic';
  static const List<String> displayFallback = [body];
  static const List<String> bodyFallback = [display];
}

/// The type scale: 44 hero number / 28 title / 20 section / 16 body /
/// 13 caption. The hero number is the loudest thing on any screen.
@immutable
class InkType extends ThemeExtension<InkType> {
  const InkType({
    required this.hero,
    required this.title,
    required this.section,
    required this.body,
    required this.bodyStrong,
    required this.caption,
    required this.captionStrong,
    required this.number,
    required this.numberSmall,
    required this.button,
  });

  factory InkType.forInk(Color ink) => InkType(
    hero: TextStyle(
      fontFamily: InkFonts.display,
      fontFamilyFallback: InkFonts.displayFallback,
      fontSize: 44,
      // 700 at most and line height 1.1 at least (brand/brand-guide.md,
      // Type): three weights app-wide, 400 / 600 / 700.
      fontWeight: FontWeight.w700,
      height: 1.1,
      letterSpacing: -0.8,
      fontFeatures: _tabular,
      color: ink,
    ),
    title: TextStyle(
      fontFamily: InkFonts.display,
      fontFamilyFallback: InkFonts.displayFallback,
      fontSize: 28,
      fontWeight: FontWeight.w700,
      height: 1.25,
      letterSpacing: -0.4,
      color: ink,
    ),
    section: TextStyle(
      fontFamily: InkFonts.display,
      fontFamilyFallback: InkFonts.displayFallback,
      fontSize: 20,
      fontWeight: FontWeight.w600,
      height: 1.35,
      color: ink,
    ),
    body: TextStyle(
      fontFamily: InkFonts.body,
      fontFamilyFallback: InkFonts.bodyFallback,
      fontSize: 16,
      fontWeight: FontWeight.w400,
      height: 1.5,
      color: ink,
    ),
    bodyStrong: TextStyle(
      fontFamily: InkFonts.body,
      fontFamilyFallback: InkFonts.bodyFallback,
      fontSize: 16,
      fontWeight: FontWeight.w600,
      height: 1.45,
      color: ink,
    ),
    caption: TextStyle(
      fontFamily: InkFonts.body,
      fontFamilyFallback: InkFonts.bodyFallback,
      fontSize: 13,
      fontWeight: FontWeight.w400,
      height: 1.45,
      color: ink,
    ),
    captionStrong: TextStyle(
      fontFamily: InkFonts.body,
      fontFamilyFallback: InkFonts.bodyFallback,
      fontSize: 13,
      fontWeight: FontWeight.w600,
      height: 1.4,
      color: ink,
    ),
    number: TextStyle(
      fontFamily: InkFonts.display,
      fontFamilyFallback: InkFonts.displayFallback,
      fontSize: 20,
      fontWeight: FontWeight.w700,
      height: 1.2,
      fontFeatures: _tabular,
      color: ink,
    ),
    numberSmall: TextStyle(
      fontFamily: InkFonts.display,
      fontFamilyFallback: InkFonts.displayFallback,
      fontSize: 13,
      fontWeight: FontWeight.w600,
      height: 1.3,
      fontFeatures: _tabular,
      color: ink,
    ),
    button: TextStyle(
      fontFamily: InkFonts.body,
      fontFamilyFallback: InkFonts.bodyFallback,
      fontSize: 16,
      fontWeight: FontWeight.w600,
      height: 1.25,
      color: ink,
    ),
  );

  final TextStyle hero;
  final TextStyle title;
  final TextStyle section;
  final TextStyle body;
  final TextStyle bodyStrong;
  final TextStyle caption;
  final TextStyle captionStrong;

  /// 20 pt figure for stats inside cards.
  final TextStyle number;

  /// 13–16 pt figure inside rows and chips.
  final TextStyle numberSmall;
  final TextStyle button;

  static InkType of(BuildContext context) {
    final ext = Theme.of(context).extension<InkType>();
    assert(
      ext != null,
      'InkType missing: build ThemeData with buildInkTheme().',
    );
    return ext!;
  }

  static const _tabular = [FontFeature.tabularFigures()];

  @override
  InkType copyWith() => this;

  @override
  InkType lerp(InkType? other, double t) {
    if (other == null) return this;
    TextStyle l(TextStyle a, TextStyle b) => TextStyle.lerp(a, b, t)!;
    return InkType(
      hero: l(hero, other.hero),
      title: l(title, other.title),
      section: l(section, other.section),
      body: l(body, other.body),
      bodyStrong: l(bodyStrong, other.bodyStrong),
      caption: l(caption, other.caption),
      captionStrong: l(captionStrong, other.captionStrong),
      number: l(number, other.number),
      numberSmall: l(numberSmall, other.numberSmall),
      button: l(button, other.button),
    );
  }
}

/// Spacing (4 pt grid), radii, sizes and the one floating shadow.
@immutable
class InkSpace extends ThemeExtension<InkSpace> {
  const InkSpace({required this.blurSigma, required this.floatingShadow});

  factory InkSpace.forColors(InkColors c, Brightness b) => InkSpace(
    blurSigma: 24,
    floatingShadow: [
      BoxShadow(
        color: c.shadow.withValues(alpha: b == Brightness.light ? 0.10 : 0.45),
        blurRadius: 56,
        spreadRadius: -6,
        offset: const Offset(0, 10),
      ),
    ],
  );

  final double blurSigma;
  final List<BoxShadow> floatingShadow;

  static const s1 = 4.0;
  static const s2 = 8.0;
  static const s3 = 12.0;
  static const s4 = 16.0;
  static const s5 = 20.0;
  static const s6 = 24.0;
  static const s8 = 32.0;
  static const s10 = 40.0;
  static const s12 = 48.0;
  static const s16 = 64.0;

  /// Screen padding.
  static const gutter = 20.0;

  /// Tiles and sheets.
  static const tile = Radius.circular(28);
  static const tileRadius = BorderRadius.all(tile);
  static const sheetRadius = BorderRadius.vertical(top: tile);

  /// Cards and inputs.
  static const card = Radius.circular(18);
  static const cardRadius = BorderRadius.all(card);

  /// Rows nested inside a card: concentric with it (18 − 8 padding).
  static const innerRadius = BorderRadius.all(Radius.circular(10));
  static const pill = StadiumBorder();
  static const pillRadius = BorderRadius.all(Radius.circular(999));

  static const hit = 48.0;
  static const controlHeight = 52.0;
  static const navHeight = 68.0;
  static const iconSize = 22.0;
  static const iconSmall = 18.0;
  static const stroke = 1.75;

  /// Room the floating nav takes at the bottom of a root screen.
  static const double navClearance = navHeight + s4 + s6;

  /// Widest a reading column grows on tablets.
  static const maxContent = 720.0;

  /// Single-column forms that stand alone (sign-in), so the fields do not
  /// stretch across a tablet.
  static const maxForm = 480.0;
  static const maxWide = 1180.0;

  static InkSpace of(BuildContext context) {
    final ext = Theme.of(context).extension<InkSpace>();
    assert(
      ext != null,
      'InkSpace missing: build ThemeData with buildInkTheme().',
    );
    return ext!;
  }

  @override
  InkSpace copyWith({double? blurSigma}) => InkSpace(
    blurSigma: blurSigma ?? this.blurSigma,
    floatingShadow: floatingShadow,
  );

  @override
  InkSpace lerp(InkSpace? other, double t) {
    if (other == null) return this;
    return InkSpace(
      blurSigma: lerpDouble(blurSigma, other.blurSigma, t)!,
      floatingShadow: BoxShadow.lerpList(
        floatingShadow,
        other.floatingShadow,
        t,
      )!,
    );
  }
}

/// A critically-damped-plus spring for sheets: settles with one small
/// overshoot.
class InkSpringCurve extends Curve {
  const InkSpringCurve();

  static final _sim = SpringSimulation(
    const SpringDescription(mass: 1, stiffness: 180, damping: 20),
    0,
    1,
    0,
  );

  @override
  double transformInternal(double t) => _sim.x(t * 0.9) + t * (1 - _sim.x(0.9));
}

/// Motion roles. Every animation reads one of these through [resolve], which
/// collapses it to zero under the OS reduce-motion setting.
@immutable
class InkMotion extends ThemeExtension<InkMotion> {
  const InkMotion();

  /// Press states, chip selection.
  Duration get quick => const Duration(milliseconds: 150);

  /// Rings and bars on change.
  Duration get change => const Duration(milliseconds: 300);

  /// Numbers counting up.
  Duration get count => const Duration(milliseconds: 520);

  /// Sheets.
  Duration get sheet => const Duration(milliseconds: 420);

  /// List item opening into its page.
  Duration get open => const Duration(milliseconds: 380);

  Curve get easeOut => Curves.easeOutCubic;
  Curve get easeInOut => Curves.easeInOutCubic;
  Curve get spring => const InkSpringCurve();

  static InkMotion of(BuildContext context) {
    final ext = Theme.of(context).extension<InkMotion>();
    assert(
      ext != null,
      'InkMotion missing: build ThemeData with buildInkTheme().',
    );
    return ext!;
  }

  /// [full] normally; zero when the user asked the OS to reduce motion.
  static Duration resolve(BuildContext context, Duration full) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : full;

  @override
  InkMotion copyWith() => this;

  // Durations and curves are not interpolable; theme changes snap.
  @override
  InkMotion lerp(InkMotion? other, double t) => this;
}

extension InkContext on BuildContext {
  InkColors get ink => InkColors.of(this);
  InkType get type => InkType.of(this);
  InkSpace get space => InkSpace.of(this);
  InkMotion get motion => InkMotion.of(this);
  Duration motionFor(Duration full) => InkMotion.resolve(this, full);
  bool get reduceMotion => MediaQuery.disableAnimationsOf(this);
  bool get isRtl => Directionality.of(this) == TextDirection.rtl;
}
