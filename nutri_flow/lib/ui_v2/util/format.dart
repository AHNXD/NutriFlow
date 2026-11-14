/// Text formatting for Fresh Ink. Numbers are always Latin digits (the
/// design's rule), so nothing here goes through `intl`'s locale digits.
library;

abstract final class Fmt {
  static const _months = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  /// Single-letter weekday initials, Monday first (DateTime.weekday 1..7).
  static const _weekdayShort = ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'];
  static const _weekdayLong = [
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  /// Wraps a Latin run (a signed number, "×1.55") in a left-to-right
  /// isolate, so the sign stays in front of the number inside Arabic.
  static String ltr(String s) => '\u2066$s\u2069';

  /// Arabic-Indic digits (as some model labels carry them) to Latin.
  static String latin(String s) => s.replaceAllMapped(
    RegExp('[\u0660-\u0669]'),
    (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0x0660 + 0x30),
  );

  /// "4 نوفمبر".
  static String dayMonth(DateTime d) => '${d.day} ${_months[d.month - 1]}';

  /// "4 نوفمبر 2026".
  static String dayMonthYear(DateTime d) =>
      '${d.day} ${_months[d.month - 1]} ${d.year}';

  static String weekdayInitial(DateTime d) => _weekdayShort[d.weekday - 1];
  static String weekday(DateTime d) => _weekdayLong[d.weekday - 1];

  /// Whole number, or one decimal when it has one: 2, 2.5.
  static String num(double v, {int places = 1}) {
    if (!v.isFinite) return '—';
    if ((v - v.roundToDouble()).abs() < 0.05) return v.round().toString();
    var s = v.toStringAsFixed(places);
    while (s.contains('.') && (s.endsWith('0') || s.endsWith('.'))) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  /// Arabic number agreement for a counted noun:
  /// 1 → singular, 2 → dual, 3–10 → plural, 11+ → singular accusative.
  static String count(
    int n, {
    required String one,
    required String two,
    required String few,
    required String many,
  }) => switch (n) {
    0 => '0 $many',
    1 => one,
    2 => two,
    >= 3 && <= 10 => '$n $few',
    _ => '$n $many',
  };

  static String days(int n) =>
      count(n, one: 'يوم واحد', two: 'يومان', few: 'أيام', many: 'يومًا');

  static String plans(int n) =>
      count(n, one: 'خطة واحدة', two: 'خطتان', few: 'خطط', many: 'خطة');

  static String meals(int n) =>
      count(n, one: 'وجبة واحدة', two: 'وجبتان', few: 'وجبات', many: 'وجبة');

  static String patients(int n) =>
      count(n, one: 'مريض واحد', two: 'مريضان', few: 'مرضى', many: 'مريضًا');

  static String items(int n) =>
      count(n, one: 'صنف واحد', two: 'صنفان', few: 'أصناف', many: 'صنفًا');

  /// Greeting by local hour.
  static String greeting(DateTime now) => now.hour < 12
      ? 'صباح الخير'
      : now.hour < 18
      ? 'مساء الخير'
      : 'مساء النور';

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

/// Arabic-aware search folding: alef forms, taa marbuta, alef maqsura and
/// diacritics compare equal, so "ساره" finds "سارة".
abstract final class Fold {
  static final _diacritics = RegExp('[ً-ٰٟـ]');

  static String of(String s) => s
      .toLowerCase()
      .replaceAll(_diacritics, '')
      .replaceAll(RegExp('[إأآٱ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static bool matches(String haystack, String query) {
    final q = of(query);
    return q.isEmpty || of(haystack).contains(q);
  }
}

/// Arabic-Indic (٠–٩) and Persian (۰–۹) digits to ASCII, the Arabic
/// decimal separator (٫) to '.', and the grouping separator (٬) dropped —
/// so "1٫5" typed on an Arabic keyboard means 1.5, not 15. Applied to every
/// numeric field before parsing; stored values are always ASCII.
String asciiDigits(String input) {
  final sb = StringBuffer();
  for (final r in input.runes) {
    if (r >= 0x0660 && r <= 0x0669) {
      sb.writeCharCode(0x30 + r - 0x0660);
    } else if (r >= 0x06F0 && r <= 0x06F9) {
      sb.writeCharCode(0x30 + r - 0x06F0);
    } else if (r == 0x066B) {
      sb.write('.');
    } else if (r == 0x066C) {
      continue;
    } else {
      sb.writeCharCode(r);
    }
  }
  return sb.toString();
}
