/// Text formatting for Fresh Ink. Numbers are always Latin digits (the
/// design's rule), so nothing here goes through `intl`'s locale digits.
library;

abstract final class Format {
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
