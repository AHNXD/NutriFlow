import 'package:flutter/services.dart';

/// Number entry that works with any keyboard a dietitian is likely to use.
///
/// Arabic keyboards type Arabic-Indic digits (٠-٩) and the Arabic decimal
/// separator (٫); Persian/Urdu layouts type Eastern Arabic-Indic (۰-۹).
/// All of them become Western digits and a `.` as they are typed, so a
/// value is never silently dropped and every number in the app is stored
/// and shown in one numeral system (the one Cairo sets at equal width).
abstract final class NumberInput {
  static const _arabicIndicZero = 0x0660;
  static const _easternIndicZero = 0x06F0;

  /// Converts every supported digit and separator to ASCII, and drops the
  /// bidi marks some keyboards insert around numbers.
  static String normalize(String input) {
    final out = StringBuffer();
    for (final rune in input.runes) {
      if (rune >= _arabicIndicZero && rune <= _arabicIndicZero + 9) {
        out.writeCharCode(0x30 + rune - _arabicIndicZero);
      } else if (rune >= _easternIndicZero && rune <= _easternIndicZero + 9) {
        out.writeCharCode(0x30 + rune - _easternIndicZero);
      } else if (rune == 0x066B || rune == 0x060C || rune == 0x2C) {
        // Arabic decimal separator, Arabic comma, ASCII comma → decimal point.
        out.write('.');
      } else if (rune == 0x066C) {
        // Arabic thousands separator (٬): grouping only, never a decimal.
        continue;
      } else if (rune == 0x200E ||
          rune == 0x200F ||
          rune == 0x061C ||
          (rune >= 0x2066 && rune <= 0x2069)) {
        // LRM, RLM, ALM and the isolate controls — invisible direction marks.
        continue;
      } else {
        out.writeCharCode(rune);
      }
    }
    return out.toString();
  }

  /// Parses a value typed in any supported numeral system. Returns null for
  /// empty or malformed input.
  static double? parse(String input) {
    final text = normalize(input).trim();
    if (text.isEmpty) return null;
    return double.tryParse(text);
  }

  /// Formats a value for display and for editing: no trailing zeros, at most
  /// [decimals] places, Western digits.
  static String format(num value, {int decimals = 1}) {
    if (value == value.roundToDouble()) return value.round().toString();
    final fixed = value.toStringAsFixed(decimals);
    return fixed.contains('.')
        ? fixed
              .replaceFirst(RegExp(r'0+$'), '')
              .replaceFirst(RegExp(r'\.$'), '')
        : fixed;
  }
}

/// Keeps a number field to digits and at most one decimal point with at
/// most [decimals] places, after normalising other numeral systems. The
/// cursor stays where the user put it.
class NumberTextInputFormatter extends TextInputFormatter {
  NumberTextInputFormatter({this.decimals = 1, this.allowNegative = false});

  final int decimals;
  final bool allowNegative;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = _filter(newValue.text);
    if (text == newValue.text) return newValue;
    // Filtering runs left to right, so the filtered prefix up to the cursor
    // is exactly where the cursor belongs in the filtered text.
    final cursor = newValue.selection.baseOffset.clamp(0, newValue.text.length);
    final offset = _filter(newValue.text.substring(0, cursor)).length;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }

  String _filter(String raw) {
    final normalized = NumberInput.normalize(raw);
    final buffer = StringBuffer();
    var seenDot = false;
    var fraction = 0;
    for (var i = 0; i < normalized.length; i++) {
      final unit = normalized.codeUnitAt(i);
      if (unit >= 0x30 && unit <= 0x39) {
        if (seenDot) {
          if (fraction >= decimals) continue;
          fraction++;
        }
        buffer.writeCharCode(unit);
      } else if (unit == 0x2E && decimals > 0 && !seenDot) {
        seenDot = true;
        buffer.write('.');
      } else if (unit == 0x2D && allowNegative && buffer.isEmpty) {
        buffer.write('-');
      }
    }
    return buffer.toString();
  }
}

/// Range and presence checks for a number field. Pure; returns the message
/// to show or null.
class NumberRule {
  const NumberRule({this.min, this.max, this.required = false});

  final num? min;
  final num? max;
  final bool required;

  String? validate(
    String raw, {
    required String Function() requiredMessage,
    required String Function() notANumber,
    required String Function(String min, String max) between,
    required String Function(String min) atLeast,
    required String Function(String max) atMost,
  }) {
    final text = NumberInput.normalize(raw).trim();
    if (text.isEmpty) return required ? requiredMessage() : null;
    final value = double.tryParse(text);
    if (value == null) return notANumber();
    final lo = min;
    final hi = max;
    if (lo != null && hi != null) {
      return value < lo || value > hi
          ? between(NumberInput.format(lo), NumberInput.format(hi))
          : null;
    }
    if (lo != null && value < lo) return atLeast(NumberInput.format(lo));
    if (hi != null && value > hi) return atMost(NumberInput.format(hi));
    return null;
  }
}
