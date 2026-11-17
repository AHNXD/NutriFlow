import 'package:flutter/material.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';

/// A number that counts from its previous value to the new one (ease-out),
/// and simply shows the new value under reduced motion. The semantics
/// carry the final value, never an intermediate one.
class CountUp extends StatelessWidget {
  const CountUp({
    required this.value,
    required this.style,
    super.key,
    this.decimals = 0,
    this.suffix = '',
    this.semanticsSuffix,
  });

  final double value;
  final TextStyle style;
  final int decimals;
  final String suffix;
  final String? semanticsSuffix;

  String _fmt(double v) =>
      decimals == 0 ? v.round().toString() : Format.num(v, places: decimals);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${_fmt(value)}${semanticsSuffix ?? suffix}',
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: value),
        duration: context.motionFor(context.motion.count),
        curve: context.motion.easeOut,
        // The number is an LTR isolate (Latin digits, sign in front); a
        // unit suffix then sits on the reading-direction side of it.
        builder: (context, v, _) => Text(
          suffix.isEmpty ? _fmt(v) : '${Format.ltr(_fmt(v))}$suffix',
          style: style,
          textDirection: suffix.isEmpty ? TextDirection.ltr : null,
        ),
      ),
    );
  }
}

/// A circular initial avatar on a sunken disc.
class InkAvatar extends StatelessWidget {
  const InkAvatar({required this.name, super.key, this.size = 44, this.ring});

  final String name;
  final double size;

  /// Outline in the colour of the surface it overlaps (for stacks).
  final Color? ring;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.sunken,
          shape: BoxShape.circle,
          border: ring == null ? null : Border.all(color: ring!, width: 2.5),
        ),
        child: Text(
          Format.initial(name),
          style: context.type.bodyStrong.copyWith(
            fontFamily: InkFonts.display,
            fontSize: size * 0.4,
            height: 1,
            color: c.ink,
          ),
        ),
      ),
    );
  }
}

/// Avatars stacked with overlap, up to [max], then a "+n" disc.
class AvatarStack extends StatelessWidget {
  const AvatarStack({
    required this.names,
    required this.ring,
    super.key,
    this.size = 40,
    this.max = 4,
    this.total,
  });

  final List<String> names;
  final Color ring;
  final double size;
  final int max;

  /// How many people there are in all, when [names] holds only the first
  /// few; the "+n" counts the rest of them.
  final int? total;

  @override
  Widget build(BuildContext context) {
    final shown = names.take(max).toList();
    final extra = (total ?? names.length) - shown.length;
    final step = size * 0.68;
    final count = shown.length + (extra > 0 ? 1 : 0);
    return SizedBox(
      height: size,
      width: count == 0 ? 0 : size + step * (count - 1),
      child: Stack(
        children: [
          for (var i = 0; i < shown.length; i++)
            PositionedDirectional(
              start: step * i,
              child: InkAvatar(name: shown[i], size: size, ring: ring),
            ),
          if (extra > 0)
            PositionedDirectional(
              start: step * shown.length,
              child: Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: context.ink.inverse,
                  shape: BoxShape.circle,
                  border: Border.all(color: ring, width: 2.5),
                ),
                child: Text(
                  '+$extra',
                  textDirection: TextDirection.ltr,
                  style: context.type.numberSmall.copyWith(
                    color: context.ink.onInverse,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
