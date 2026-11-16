import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';

/// One outline icon at the system's 1.75 stroke. Directional icons mirror
/// under RTL; the rest never do.
class InkIcon extends StatelessWidget {
  const InkIcon(
    this.icon, {
    super.key,
    this.size = InkSpace.iconSize,
    this.color,
    this.semanticLabel,
  });

  final InkIcons icon;
  final double size;
  final Color? color;

  /// Null for decorative icons (the default): they are hidden from screen
  /// readers, and the control around them carries the label.
  final String? semanticLabel;

  static final _cache = <InkIcons, String>{};

  static String _svg(InkIcons icon) => _cache.putIfAbsent(
    icon,
    () =>
        '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" '
        'viewBox="0 0 24 24" fill="none" stroke="#000" '
        'stroke-width="${InkSpace.stroke}" stroke-linecap="round" '
        'stroke-linejoin="round">${icon.body}</svg>',
  );

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? IconTheme.of(context).color ?? context.ink.ink;
    Widget glyph = SvgPicture.string(
      _svg(icon),
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(resolved, BlendMode.srcIn),
      excludeFromSemantics: true,
    );
    if (icon.isDirectional && context.isRtl) {
      glyph = Transform.flip(flipX: true, child: glyph);
    }
    glyph = SizedBox.square(dimension: size, child: glyph);
    if (semanticLabel == null) return ExcludeSemantics(child: glyph);
    return Semantics(label: semanticLabel, image: true, child: glyph);
  }
}
