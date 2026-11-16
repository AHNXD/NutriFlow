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
