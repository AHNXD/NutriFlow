/// The opening words of a long text, to name it in a confirmation title or
/// a tooltip: «حذف نصيحة «نوم سبع ساعات يساعد على ضبط…»؟». A closing full
/// stop is dropped so it does not sit against the quote mark.
String excerpt(String text, {int words = 6}) {
  final parts = text.trim().split(RegExp(r'\s+'));
  if (parts.length > words) return '${parts.take(words).join(' ')}…';
  return text.trim().replaceFirst(RegExp(r'[.。!؛،]+$'), '');
}
