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

/// The app tile (brand blue, white mark, mint dot): what the launch screen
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
