/// One line of arithmetic, emitted by the code that performed it.
///
/// The point of this type is that steps are produced **by** the
/// calculation, not re-derived next to it for display. A screen that
/// rebuilt the arithmetic itself could drift from the number it claims to
/// explain — and a dietitian checking the working would then be shown a
/// sum that is not the one the plan used.
library;

class CalcStep {
  const CalcStep({
    required this.label,
    required this.expression,
    required this.result,
    this.unit,
    this.note,
    this.source,
  });

  /// What is being worked out — "Basal metabolic rate (BMR)".
  final String label;

  /// The arithmetic with the patient's own numbers substituted in, e.g.
  /// `10×80 + 6.25×175 − 5×35 + 5`.
  final String expression;

  /// The value [expression] comes to, already formatted.
  final String result;

  /// Unit of [result], shown after it.
  final String? unit;

  /// Anything the number alone would hide — a rounding, a clamp, a reason.
  final String? note;

  /// Where the constants come from, so the working is checkable against a
  /// publication rather than taken on trust.
  final String? source;

  /// Formats a number the way the expressions do: no trailing zeros, and
  /// at most [places] decimals.
  static String n(double v, {int places = 2}) {
    if (!v.isFinite) return '—';
    if (v == v.roundToDouble()) return v.round().toString();
    var s = v.toStringAsFixed(places);
    while (s.contains('.') && (s.endsWith('0') || s.endsWith('.'))) {
      s = s.substring(0, s.length - 1);
    }
    // A tiny negative (a float residue) rounds to "-0", which is zero.
    return s == '-0' ? '0' : s;
  }

  /// Renders a signed addend for building expressions: `+ 5` or `− 161`.
  /// Uses the Unicode minus, matching the rest of the app's output.
  static String signed(double v, {int places = 2}) =>
      v < 0 ? '− ${n(-v, places: places)}' : '+ ${n(v, places: places)}';
}
