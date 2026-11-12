import 'package:flutter/material.dart';

import '../models/calc_step.dart';
import '../theme/tokens.dart';

/// Collapsed-by-default panel showing the arithmetic behind a result.
///
/// Expansion state lives with the caller rather than inside this widget, so
/// one control can open or close every panel on a screen at once — a
/// dietitian checking a whole calculation should not have to tap six times.
class CalcStepsPanel extends StatelessWidget {
  const CalcStepsPanel({
    super.key,
    required this.steps,
    required this.expanded,
    required this.onToggle,
    this.title = 'كيف تم الحساب؟',
  });

  final List<CalcStep> steps;
  final bool expanded;
  final VoidCallback onToggle;
  final String title;

  /// "خطوة واحدة", "خطوتان", "5 خطوات", "12 خطوة".
  static String _count(int n) => switch (n) {
    1 => 'خطوة واحدة',
    2 => 'خطوتان',
    >= 3 && <= 10 => '$n خطوات',
    _ => '$n خطوة',
  };

  @override
  Widget build(BuildContext context) {
    if (steps.isEmpty) return const SizedBox.shrink();
    final p = context.palette;
    final m = context.metrics;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: expanded,
          child: InkWell(
            onTap: onToggle,
            borderRadius: m.controlRadius,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: m.hitTarget),
              child: Row(
                children: [
                  Icon(
                    expanded ? Icons.unfold_less : Icons.unfold_more,
                    size: m.iconMedium,
                    color: p.accent,
                  ),
                  SizedBox(width: m.s2),
                  Expanded(
                    child: Text(
                      expanded ? 'إخفاء التفاصيل' : title,
                      style: context.text.labelMedium?.copyWith(
                        color: p.accent,
                      ),
                    ),
                  ),
                  if (!expanded)
                    Text(_count(steps.length), style: context.text.bodySmall),
                ],
              ),
            ),
          ),
        ),
        if (expanded)
          Padding(
            padding: EdgeInsetsDirectional.only(bottom: m.s3),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: p.sunken,
                borderRadius: m.controlRadius,
              ),
              child: Padding(
                padding: EdgeInsetsDirectional.all(m.s3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < steps.length; i++) ...[
                      if (i > 0)
                        Padding(
                          padding: EdgeInsetsDirectional.symmetric(
                            vertical: m.s2,
                          ),
                          child: const Divider(height: 1),
                        ),
                      _StepRow(index: i + 1, step: steps[i]),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.index, required this.step});

  final int index;
  final CalcStep step;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final maths = context.text.bodyMedium?.copyWith(
      fontFeatures: context.numbers.figure.fontFeatures,
    );
    final muted = context.text.bodyMedium?.copyWith(color: p.inkMuted);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox.square(
          dimension: m.iconMedium + m.s1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: p.accentWeak,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                '$index',
                style: context.text.labelSmall?.copyWith(color: p.accent),
              ),
            ),
          ),
        ),
        SizedBox(width: m.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(step.label, style: context.text.labelMedium),
              SizedBox(height: m.s1),
              // The arithmetic reads left-to-right even in an RTL layout,
              // because it is maths, not Arabic prose.
              Directionality(
                textDirection: TextDirection.ltr,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: step.expression, style: maths),
                        TextSpan(text: '  =  ', style: muted),
                        TextSpan(
                          text: step.result,
                          style: maths?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        if (step.unit != null)
                          TextSpan(text: ' ${step.unit}', style: muted),
                      ],
                    ),
                  ),
                ),
              ),
              if (step.note != null) ...[
                SizedBox(height: m.s1),
                Text(step.note!, style: muted),
              ],
              if (step.source != null) ...[
                SizedBox(height: m.s1),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsetsDirectional.only(top: m.s1 / 2),
                      child: Icon(
                        Icons.menu_book_outlined,
                        size: m.iconSmall,
                        color: p.inkMuted,
                      ),
                    ),
                    SizedBox(width: m.s1),
                    Expanded(
                      child: Text(step.source!, style: context.text.bodySmall),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
