import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/ui/arabic_text.dart';

void main() {
  test('search folds common spelling variants', () {
    expect(ArabicText.matches('سلطة تبولة', 'سلطه'), isTrue);
    expect(ArabicText.matches('الأومليت', 'الاومليت'), isTrue);
    expect(ArabicText.matches('مستشفى', 'مستشفي'), isTrue);
    expect(ArabicText.matches('سَلَطَة', 'سلطة'), isTrue);
    expect(ArabicText.matches('Omega 3', 'omega'), isTrue);
    expect(ArabicText.matches('بيض', 'دجاج'), isFalse);
    expect(ArabicText.matches('أي شيء', ''), isTrue);
  });

  test('day counts agree with the number', () {
    expect(ArabicText.days(1), 'يوم واحد');
    expect(ArabicText.days(2), 'يومان');
    expect(ArabicText.days(7), '7 أيام');
    expect(ArabicText.days(14), '14 يومًا');
  });

  test('dates read as day and month', () {
    expect(ArabicText.dayMonth(DateTime(2026, 11, 9)), '9 نوفمبر');
  });
}
