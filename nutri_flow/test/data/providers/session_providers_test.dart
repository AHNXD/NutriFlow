import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/data/providers/session_providers.dart';

void main() {
  group('password rules match the backend (Python counts code points)', () {
    test('five emoji (ten UTF-16 units) are too short', () {
      expect(passwordProblem('😀🍎🥕🥑🍋'), PasswordProblem.tooShort);
    });

    test('distinct characters are code points, not UTF-16 halves', () {
      // Python: len 10, set of 3 -> weak. UTF-16 halves made it 4+ distinct.
      expect(
        passwordProblem('😀🍎🥕😀🍎🥕😀🍎🥕😀'),
        PasswordProblem.tooSimple,
      );
    });

    test('Arabic-Indic digits only are as weak as Latin digits', () {
      expect(passwordProblem('٠١٢٣٤٥٦٧٨٩'), PasswordProblem.tooSimple);
      expect(passwordProblem('۰۱۲۳۴۵۶۷۸۹'), PasswordProblem.tooSimple);
      expect(passwordProblem('0123456789'), PasswordProblem.tooSimple);
    });

    test('a good Arabic password passes', () {
      expect(passwordProblem('كلمة-سر-قوية'), isNull);
    });
  });
}
