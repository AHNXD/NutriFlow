/// Language-neutral text formatting for Fresh Ink. Numbers are always
/// Latin digits (the design's rule), so nothing here goes through `intl`'s
/// locale digits. Dates, counted nouns and greetings are in the app's
/// language and live in `lib/l10n/app_format.dart` (`AppFormat`).
library;

abstract final class Format {
  /// Wraps a Latin run (a signed number, "×1.55") in a left-to-right
  /// isolate, so the sign stays in front of the number inside Arabic.
  static String ltr(String s) => '\u2066$s\u2069';

  /// Arabic-Indic digits (as some model labels carry them) to Latin.
  static String latin(String s) => s.replaceAllMapped(
    RegExp('[\u0660-\u0669]'),
    (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0x0660 + 0x30),
  );

  /// [v] rounded to at most [places] decimals, trailing zeros dropped:
  /// 2, 2.5, and with `places: 2` a price of 9.99 stays 9.99.
  static String num(double v, {int places = 1}) {
    if (!v.isFinite) return '—';
    var s = v.toStringAsFixed(places);
    if (s.contains('.')) {
      while (s.endsWith('0')) {
        s = s.substring(0, s.length - 1);
      }
      if (s.endsWith('.')) s = s.substring(0, s.length - 1);
    }
    // A small negative rounds to "-0", which is just zero.
    return s == '-0' ? '0' : s;
  }

  /// A change: "+1.2", "−0.9" (a true minus sign) or "0", in a
  /// left-to-right isolate so the sign stays in front inside Arabic.
  static String signed(double v, {int places = 1}) {
    final text = num(v.abs(), places: places);
    if (text == '0') return ltr('0');
    return ltr('${v < 0 ? '−' : '+'}$text');
  }

  /// First letter of the first word, for avatars.
  static String initial(String name) {
    final t = name.trim();
    if (t.isEmpty) return '؟';
    final first = t.split(RegExp(r'\s+')).first;
    // Skip the definite article so "الهام" shows ه… not ا.
    final word = first.startsWith('ال') && first.length > 3
        ? first.substring(2)
        : first;
    return String.fromCharCode(word.runes.first);
  }
}
