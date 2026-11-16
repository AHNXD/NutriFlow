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
