import 'package:flutter/material.dart';

import '../models/calc_step.dart';
import '../theme/app_theme.dart';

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

  @override
  Widget build(BuildContext context) {
    if (steps.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(AppRadius.control),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(
                  expanded ? Icons.unfold_less : Icons.unfold_more,
                  size: 18,
                  color: AppColors.blue,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    expanded ? 'إخفاء التفاصيل' : title,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: AppColors.blue,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (!expanded)
                  Text(
                    '${steps.length} خطوة',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
        ),
        if (expanded)
          Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(AppRadius.control),
              border: Border.all(color: AppColors.outline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < steps.length; i++) ...[
                  _StepRow(index: i + 1, step: steps[i]),
                  if (i != steps.length - 1) const Divider(height: 18),
                ],
              ],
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
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.blue.withValues(alpha: 0.11),
            shape: BoxShape.circle,
          ),
          child: Text(
            '$index',
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppColors.blue,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                step.label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              // The arithmetic reads left-to-right even in an RTL layout,
              // because it is maths, not Arabic prose.
              Directionality(
                textDirection: TextDirection.ltr,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: step.expression,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontFamily: 'monospace',
                            color: AppColors.ink,
                          ),
                        ),
                        TextSpan(
                          text: '  =  ',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.inkMuted,
                          ),
                        ),
                        TextSpan(
                          text: step.result,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w800,
                            color: AppColors.navy,
                          ),
                        ),
                        if (step.unit != null)
                          TextSpan(
                            text: ' ${step.unit}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.inkMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (step.note != null) ...[
                const SizedBox(height: 4),
                Text(
                  step.note!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.inkMuted,
                  ),
                ),
              ],
              if (step.source != null) ...[
                const SizedBox(height: 3),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.menu_book_outlined,
                      size: 12,
                      color: AppColors.inkMuted,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        step.source!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppColors.inkMuted,
                        ),
                      ),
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
