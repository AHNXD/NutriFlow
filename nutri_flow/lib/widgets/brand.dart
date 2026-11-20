import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/brand.dart';
import 'package:nutri_flow/theme/brand_art.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';

/// The NutriFlow lockup: the mark with the name in English and Arabic.
/// In right-to-left layouts the mark sits on the right and the Arabic
/// name comes first. A picture, so it keeps its size at any text scale;
/// screen readers hear the app's name.
class BrandLockup extends StatelessWidget {
  const BrandLockup({super.key, this.height = BrandSize.lockupHeight});

  final double height;

  @override
  Widget build(BuildContext context) {
    final svg = fillBrandArt(
      context.isRtl ? BrandArt.lockupRtl : BrandArt.lockup,
      BrandColours.logo(context.ink, Theme.of(context).brightness),
    );
    return Semantics(
      label: AppLocalizations.of(context).brandName,
      image: true,
      child: SvgPicture.string(
        svg,
        width: BrandSize.lockupWidth(height),
        height: height,
        excludeFromSemantics: true,
      ),
    );
  }
}

/// The NutriFlow mark alone, for places too tight for the lockup (the
/// brand guide: below a 24 px lockup, use the mark). Never mirrored: it is
/// symmetrical. [reverse] draws it all in white (mono-reverse) for the
/// brand band; otherwise it follows the theme (Forest in light, near white
/// with the green dot in dark). A picture, so it keeps its size at any
/// text scale; screen readers hear the app's name.
class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.size = BrandSize.mark,
    this.reverse = false,
  });

  final double size;
  final bool reverse;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    return Semantics(
      label: AppLocalizations.of(context).brandName,
      image: true,
      child: SvgPicture.string(
        fillBrandArt(
          BrandArt.mark,
          reverse
              ? BrandColours.reverse(c)
              : BrandColours.logo(c, Theme.of(context).brightness),
        ),
        width: size,
        height: size,
        excludeFromSemantics: true,
      ),
    );
  }
}

/// Tells the pages below that something around them (the admin sidebar)
/// already shows the logo, so their headers do not repeat it.
class BrandScope extends InheritedWidget {
  const BrandScope({required this.shown, required super.child, super.key});

  /// True when the logo is already on screen around the child.
  final bool shown;

  /// Whether a [BrandScope] above [context] already shows the logo.
  static bool shownAbove(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BrandScope>()?.shown ?? false;

  @override
  bool updateShouldNotify(BrandScope oldWidget) => shown != oldWidget.shown;
}

/// The app tile (Forest, white mark, green dot): what the launch screen
/// shows, so the hand-over from the native launch screen is seamless.
class BrandTile extends StatelessWidget {
  const BrandTile({super.key, this.size = BrandSize.tile});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: AppLocalizations.of(context).brandName,
    image: true,
    child: SvgPicture.string(
      fillBrandArt(BrandArt.tile, BrandColours.tile(context.ink)),
      width: size,
      height: size,
      excludeFromSemantics: true,
    ),
  );
}
