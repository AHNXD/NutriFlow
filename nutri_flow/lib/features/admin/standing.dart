import 'package:flutter/material.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';

extension StandingText on DietitianSummary {
  /// Where this dietitian stands, in words (never colour alone).
  String standingLine(AppLocalizations l10n) => switch (standing) {
    Standing.active => l10n.adminStandingActive(daysLeft),
    Standing.expiring => l10n.adminStandingExpiring(daysLeft),
    Standing.expired => switch (endsAt) {
      null => l10n.adminStandingExpired,
      final end => l10n.adminStandingExpiredOn(l10n.dayMonthYear(end)),
    },
    Standing.none => l10n.adminStandingNone,
    Standing.disabled => l10n.adminStandingDisabled,
  };
}

/// The standing's mark: icon + label, coloured as a third signal.
class StandingBadge extends StatelessWidget {
  const StandingBadge({required this.dietitian, super.key});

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
                dietitian.standingLine(AppLocalizations.of(context)),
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
