import 'package:flutter/material.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/ink_l10n.dart';

/// A macro and its fixed colour. The same three colours appear in every
/// chart, chip and the PDF.
enum Macro {
  protein,
  carbs,
  fat;

  /// The short name shown in charts and chips.
  String label(AppLocalizations l10n) => switch (this) {
    Macro.protein => l10n.macroProtein,
    Macro.carbs => l10n.widgetsMacroCarbs,
    Macro.fat => l10n.macroFat,
  };

  Color fill(InkColors c) => switch (this) {
    Macro.protein => c.protein,
    Macro.carbs => c.carbs,
    Macro.fat => c.fat,
  };

  /// The same hue at text contrast on the current surface.
  Color text(InkColors c) => switch (this) {
    Macro.protein => c.proteinText,
    Macro.carbs => c.carbsText,
    Macro.fat => c.fatText,
  };
}

/// One horizontal bar split into the three macro shares of energy.
/// Animates on change. Segments are separated by a 2 pt gap so they read
/// apart even in greyscale; each is labelled underneath by the caller.
class MacroSplitBar extends StatelessWidget {
  const MacroSplitBar({
    required this.shares,
    super.key,
    this.height = 12,
    this.track,
  });

  /// Fractions per macro (need not sum to 1; drawn proportionally).
  final Map<Macro, double> shares;
  final double height;
  final Color? track;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final total = shares.values.fold<double>(0, (a, b) => a + b);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: InkSpace.pillRadius,
        child: SizedBox(
          height: height,
          child: ColoredBox(
            color: track ?? c.sunken,
            child: total <= 0
                ? const SizedBox.expand()
                : LayoutBuilder(
                    builder: (context, box) => Row(
                      children: [
                        for (final m in Macro.values)
                          AnimatedContainer(
                            duration: context.motionFor(context.motion.change),
                            curve: context.motion.easeOut,
                            width: box.maxWidth * ((shares[m] ?? 0) / total),
                            decoration: BoxDecoration(
                              color: m.fill(c),
                              border: BorderDirectional(
                                end: BorderSide(
                                  color: track ?? c.surface,
                                  width: m == Macro.fat ? 0 : 2,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// A single fill bar against a target. Over the target, the fill turns
/// Danger, the bar shows a notch at 100 %, and the caller's label says
/// "over" in words.
class MeterBar extends StatelessWidget {
  const MeterBar({
    required this.value,
    required this.target,
    required this.color,
    super.key,
    this.height = 8,
    this.track,
  });

  final double value;
  final double target;
  final Color color;
  final double height;
  final Color? track;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final over = target > 0 && value > target * 1.0001;
    final fraction = target <= 0 ? 0.0 : (value / target).clamp(0.0, 1.0);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: InkSpace.pillRadius,
        child: SizedBox(
          height: height,
          child: ColoredBox(
            color: track ?? c.sunken,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: fraction),
                duration: context.motionFor(context.motion.change),
                curve: context.motion.easeOut,
                builder: (context, f, _) => FractionallySizedBox(
                  widthFactor: f,
                  heightFactor: 1,
                  child: ColoredBox(color: over ? c.danger : color),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Seven vertical bars, one per day, oldest at the start edge. Days with
/// plans get the colour and their count; empty days are a short stub with
/// no number. Today is marked by its weekday label in bold with a dot
/// under it, not by colour, so the colour always means "there is data".
class WeekBars extends StatelessWidget {
  const WeekBars({
    required this.days,
    required this.counts,
    required this.barColor,
    required this.emptyColor,
    required this.labelColor,
    super.key,
    this.height = 96,
  });

  final List<DateTime> days;
  final List<int> counts;
  final Color barColor;
  final Color emptyColor;
  final Color labelColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    final l10n = inkL10n(context);
    final t = context.type;
    final c = context.ink;
    final max = counts.fold<int>(1, (a, b) => b > a ? b : a);
    final total = counts.fold<int>(0, (a, b) => a + b);
    final perDay = l10n.joinList([
      for (var i = 0; i < days.length; i++)
        l10n.widgetsWeekdayCount(l10n.weekday(days[i]), counts[i]),
    ]);
    return Semantics(
      label: l10n.widgetsWeekBarsSummary(l10n.plans(total), perDay),
      container: true,
      child: ExcludeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < days.length; i++)
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      counts[i] == 0 ? '' : '${counts[i]}',
                      style: t.numberSmall.copyWith(color: c.ink),
                    ),
                    const SizedBox(height: InkSpace.s1),
                    SizedBox(
                      height: height,
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: counts[i] / max),
                          duration: context.motionFor(
                            context.motion.change * 2,
                          ),
                          curve: context.motion.easeOut,
                          builder: (context, f, _) => Container(
                            width: 22,
                            height: 6 + (height - 6) * f,
                            decoration: BoxDecoration(
                              color: counts[i] == 0 ? emptyColor : barColor,
                              borderRadius: InkSpace.pillRadius,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: InkSpace.s2),
                    Text(
                      l10n.weekdayInitial(days[i]),
                      style:
                          (i == days.length - 1 ? t.captionStrong : t.caption)
                              .copyWith(
                                color: i == days.length - 1
                                    ? c.ink
                                    : labelColor,
                              ),
                    ),
                    const SizedBox(height: 2),
                    Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i == days.length - 1 ? c.ink : null,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
