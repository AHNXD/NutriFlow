/// Arabic text helpers shared by every screen: search that tolerates common
/// spelling variants, and counts and dates written the way Arabic reads.
abstract final class ArabicText {
  static final _diacritics = RegExp('[ً-ْٰـ]');

  /// Folds the spellings people use interchangeably, so "سلطه" finds
  /// "سلطة" and "الاومليت" finds "الأومليت": hamza forms of alef, taa
  /// marbuta, alef maqsura, diacritics and tatweel. Also lower-cases Latin.
  static String fold(String input) => input
      .replaceAll(_diacritics, '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .toLowerCase()
      .trim();

  /// Whether [text] contains [query], ignoring the variants [fold] folds.
  static bool matches(String text, String query) {
    final q = fold(query);
    return q.isEmpty || fold(text).contains(q);
  }

  /// "يوم واحد", "يومان", "7 أيام", "14 يومًا".
  static String days(int n) => switch (n) {
    1 => 'يوم واحد',
    2 => 'يومان',
    >= 3 && <= 10 => '$n أيام',
    _ => '$n يومًا',
  };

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

  /// "9 نوفمبر".
  static String dayMonth(DateTime d) => '${d.day} ${_months[d.month - 1]}';
}
