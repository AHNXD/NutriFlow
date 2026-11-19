import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/page.dart';

/// [hero] is brand with the system's one gradient; use it for the single
/// hero tile of a screen. [brand] is the same colour, solid.
///
/// [selected] marks the chosen card in a pick list (same colours as a
/// selected chip in each theme).
enum InkTileTone { surface, brand, hero, inverse, sunken, selected }

/// A tile (radius 28) or card (radius 18). Depth comes only from the
/// contrast between [InkTileTone]s; nothing here casts a shadow.
class InkTile extends StatelessWidget {
  const InkTile({
    required this.child,
    super.key,
    this.tone = InkTileTone.surface,
    this.padding = const EdgeInsetsDirectional.all(InkSpace.s5),
    this.onTap,
    this.radius = InkSpace.tileRadius,
    this.semanticLabel,
  });

  /// Radius 18: cards and list groups.
  const InkTile.card({
    required this.child,
    super.key,
    this.tone = InkTileTone.surface,
    this.padding = const EdgeInsetsDirectional.all(InkSpace.s4),
    this.onTap,
    this.semanticLabel,
  }) : radius = InkSpace.cardRadius;

  final Widget child;
  final InkTileTone tone;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final BorderRadius radius;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final decoration = switch (tone) {
      InkTileTone.surface => BoxDecoration(
        color: c.surface,
        borderRadius: radius,
      ),
      InkTileTone.sunken => BoxDecoration(
        color: c.sunken,
        borderRadius: radius,
      ),
      InkTileTone.inverse => BoxDecoration(
        color: c.inverse,
        borderRadius: radius,
      ),
      InkTileTone.brand => BoxDecoration(color: c.brand, borderRadius: radius),
      InkTileTone.selected => BoxDecoration(
        color: c.selected,
        borderRadius: radius,
      ),
      // The one gradient the system allows: brand to a slightly deeper
      // brand, top-start to bottom-end, inside the hero tile.
      InkTileTone.hero => BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [c.brand, c.brandDeep],
        ),
      ),
    };
    final fg = switch (tone) {
      InkTileTone.brand || InkTileTone.hero => c.onBrand,
      InkTileTone.inverse => c.onInverse,
      InkTileTone.selected => c.onSelected,
      _ => c.ink,
    };
    Widget body = Padding(padding: padding, child: child);
    if (onTap != null) {
      body = Material(
        type: MaterialType.transparency,
        child: InkWell(onTap: onTap, borderRadius: radius, child: body),
      );
    }
    body = DecoratedBox(
      decoration: decoration,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: fg),
        child: IconTheme.merge(
          data: IconThemeData(color: fg),
          child: body,
        ),
      ),
    );
    if (semanticLabel != null) {
      body = Semantics(
        label: semanticLabel,
        button: onTap != null,
        container: true,
        child: body,
      );
    }
    return body;
  }
}

/// The frosted, always-dark chrome. Used on exactly two things: the
/// floating nav and the plan builder's pinned totals bar.
class FrostedBar extends StatelessWidget {
  const FrostedBar({
    required this.child,
    super.key,
    this.radius = InkSpace.pillRadius,
    this.padding = EdgeInsetsDirectional.zero,
  });

  final Widget child;
  final BorderRadius radius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final s = context.space;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: s.floatingShadow,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: s.blurSigma, sigmaY: s.blurSigma),
          child: DecoratedBox(
            // 86 % opaque, so the bar stays legible where blur is not
            // supported, plus a visible hairline edge against whatever
            // scrolls beneath it.
            decoration: BoxDecoration(
              color: c.inverse.withValues(alpha: 0.86),
              borderRadius: radius,
              border: Border.all(
                color: c.onInverseMuted.withValues(alpha: 0.35),
              ),
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// A 20 pt section heading with an optional trailing action.
class InkSectionHeader extends StatelessWidget {
  const InkSectionHeader(
    this.title, {
    super.key,
    this.trailing,
    this.top = InkSpace.s8,
    this.bottom = InkSpace.s3,
  });

  final String title;
  final Widget? trailing;
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.only(top: top, bottom: bottom),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: context.type.section),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// A row inside a card group: leading, title/subtitle, trailing. 56 pt
/// minimum height.
class InkRow extends StatelessWidget {
  const InkRow({
    required this.title,
    super.key,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.titleStyle,
    this.semanticLabel,
    this.padding = const EdgeInsetsDirectional.symmetric(
      horizontal: InkSpace.s4,
      vertical: InkSpace.s3,
    ),
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final TextStyle? titleStyle;
  final String? semanticLabel;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    // With large text a trailing wider than an icon (a badge, a figure,
    // a pair of actions) goes under the title: beside it, it would leave
    // the title a sliver or run off the row.
    final stacked =
        trailing != null &&
        largeText(context) &&
        trailing is! InkIcon &&
        trailing is! InkIconButton;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: padding,
        child: Row(
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: InkSpace.s3),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: titleStyle ?? t.bodyStrong),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Text(
                      subtitle!,
                      style: t.caption.copyWith(color: c.inkMuted),
                    ),
                  if (stacked) ...[
                    const SizedBox(height: InkSpace.s2),
                    trailing!,
                  ],
                ],
              ),
            ),
            if (trailing != null && !stacked) ...[
              const SizedBox(width: InkSpace.s3),
              trailing!,
            ],
          ],
        ),
      ),
    );
    final body = onTap == null
        ? row
        : InkWell(onTap: onTap, borderRadius: InkSpace.innerRadius, child: row);
    final excluded = semanticLabel != null;
    return Semantics(
      label: semanticLabel,
      button: onTap != null,
      // Excluding the children also drops the InkWell's tap action; the
      // node then carries it itself so a screen reader can still open it.
      onTap: excluded ? onTap : null,
      excludeSemantics: excluded,
      child: body,
    );
  }
}

/// Rows stacked in one surface card, separated by hairlines.
class InkGroup extends StatelessWidget {
  const InkGroup({required this.children, super.key, this.tone});

  final List<Widget> children;
  final InkTileTone? tone;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    return InkTile.card(
      tone: tone ?? InkTileTone.surface,
      padding: const EdgeInsetsDirectional.symmetric(vertical: InkSpace.s1),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: InkSpace.s4,
                  ),
                  child: Divider(color: c.hairline),
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}
