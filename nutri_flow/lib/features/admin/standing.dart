import 'package:flutter/material.dart';

import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/core/text/format.dart';

extension StandingText on DietitianSummary {
  /// Where this dietitian stands, in words (never colour alone).
  String get standingLine => switch (standing) {
    Standing.active => 'فعّال · ${Format.days(daysLeft)}',
    Standing.expiring => 'ينتهي خلال ${Format.days(daysLeft)}',
    Standing.expired =>
      endsAt == null ? 'منتهٍ' : 'انتهى ${Format.dayMonthYear(endsAt!)}',
    Standing.none => 'بلا اشتراك',
    Standing.disabled => 'موقوف',
  };
}

/// The standing's mark: icon + label, coloured as a third signal.
class StandingBadge extends StatelessWidget {
  const StandingBadge({super.key, required this.dietitian});

  final DietitianSummary dietitian;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final (icon, fg, bg) = switch (dietitian.standing) {
      Standing.active => (InkIcons.success, c.onSelected, c.selected),
      Standing.expiring => (InkIcons.hourglass, c.onAccent, c.accent),
      Standing.expired => (InkIcons.clock, c.dangerText, c.sunken),
      Standing.none => (InkIcons.info, c.inkMuted, c.sunken),
      Standing.disabled => (InkIcons.ban, c.dangerText, c.sunken),
    };
    return DecoratedBox(
      decoration: BoxDecoration(color: bg, borderRadius: InkSpace.innerRadius),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: InkSpace.s2,
          vertical: InkSpace.s1,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkIcon(icon, size: InkSpace.iconSmall, color: fg),
            const SizedBox(width: InkSpace.s1),
            Flexible(
              child: Text(
                dietitian.standingLine,
                style: t.captionStrong.copyWith(color: fg),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
