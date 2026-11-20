import 'package:flutter/material.dart';
import 'package:nutri_flow/core/models/plan_style.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/ink_l10n.dart';

/// The plan style switch (recipes, portions, mixed) with one line on what
/// the chosen style means. Used when a plan is made and when its style is
/// changed later.
class PlanStylePicker extends StatelessWidget {
  const PlanStylePicker({
    required this.value,
    required this.onChanged,
    super.key,
    this.showLabel = true,
  });

  final PlanStyle value;
  final ValueChanged<PlanStyle> onChanged;

  /// The "Plan style" heading above the switch (off where the sheet's
  /// own title already says it).
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = inkL10n(context);
    final t = context.type;
    final c = context.ink;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showLabel) ...[
          Text(l10n.planStyleLabel, style: t.captionStrong),
          const SizedBox(height: InkSpace.s2),
        ],
        InkSegmented<PlanStyle>(
          semanticLabel: l10n.planStyleLabel,
          segments: [for (final s in PlanStyle.values) (s, s.label(l10n))],
          selected: value,
          onChanged: onChanged,
        ),
        const SizedBox(height: InkSpace.s2),
        Semantics(
          liveRegion: true,
          child: Text(
            value.hint(l10n),
            style: t.caption.copyWith(color: c.inkMuted),
          ),
        ),
      ],
    );
  }
}
