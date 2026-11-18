import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/text/fold.dart';

void main() {
  test('diacritics and tatweel fold away', () {
    expect(Fold.of('سَلَطَة'), Fold.of('سلطه'));
    expect(Fold.of('ســلطة'), Fold.of('سلطة'));
    expect(Fold.of('الرَّحمٰن'), Fold.of('الرحمن'));
  });

  test('Arabic-Indic digits are kept, so a search for a number still '
      'narrows the list', () {
    expect(Fold.of('خطة ٣'), isNot(Fold.of('خطة ')));
    expect(Fold.matches('وجبة ٣', '٣'), isTrue);
    expect(Fold.matches('وجبة ٤', '٣'), isFalse);
  });
}
