import 'package:nutri_flow/core/text/ascii_digits.dart';

/// What a typed measurement reads as. A field is never "empty" because
/// its text could not be read: [NumberInvalid] and [NumberTooPrecise]
/// block a save, so a value is never dropped without a word.
sealed class NumberInput {
  const NumberInput();

  /// Reads [text] as a plain decimal: digits (any keyboard's, through
  /// [asciiDigits]), at most one '.', no sign, no exponent. Not
  /// double.tryParse alone, which also reads '-5', 'NaN', 'Infinity' and
  /// '1e9'. More than [decimals] places is refused rather than rounded.
  static NumberInput parse(String text, {required int decimals}) {
    final t = asciiDigits(text.trim());
    if (t.isEmpty) return const NumberEmpty();
    if (!RegExp(r'^(\d+(\.\d*)?|\.\d+)$').hasMatch(t)) {
      return const NumberInvalid();
    }
    final v = double.parse(t);
    if (!v.isFinite) return const NumberInvalid();
    final dot = t.indexOf('.');
    final places = dot < 0 ? 0 : t.length - dot - 1;
    // "72.50" holds no more than "72.5": trailing zeros are not precision.
    final significant = dot < 0
        ? 0
        : t.substring(dot + 1).replaceFirst(RegExp(r'0+$'), '').length;
    if (places > 0 && significant > decimals) {
      return NumberTooPrecise(decimals);
    }
    return NumberValue(v);
  }
}

final class NumberEmpty extends NumberInput {
  const NumberEmpty();
}

final class NumberInvalid extends NumberInput {
  const NumberInvalid();
}

final class NumberTooPrecise extends NumberInput {
  const NumberTooPrecise(this.decimals);
  final int decimals;
}

final class NumberValue extends NumberInput {
  const NumberValue(this.value);
  final double value;
}
