import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/nutrition/calc_step.dart';
import 'package:nutri_flow/core/text/format.dart';

void main() {
  group('Format.num', () {
    test('keeps the decimals it is asked for', () {
      // Prices are shown, and prefilled into the package editor, with
      // two places: 9.99 must not become 10.
      expect(Format.num(9.99, places: 2), '9.99');
      expect(Format.num(19.97, places: 2), '19.97');
      expect(Format.num(4.04, places: 2), '4.04');
    });

    test('drops zeros a value does not need', () {
      expect(Format.num(2), '2');
      expect(Format.num(2.5), '2.5');
      expect(Format.num(2.04), '2');
      expect(Format.num(2.96), '3');
      expect(Format.num(12.50, places: 2), '12.5');
      expect(Format.num(7, places: 0), '7');
    });

    test('a value that rounds to zero is "0", never "-0"', () {
      expect(Format.num(-0.01), '0');
      expect(Format.num(-0.001, places: 2), '0');
      expect(Format.num(-0.4), '-0.4');
    });

    test('a non-number is a dash', () {
      expect(Format.num(double.nan), '—');
      expect(Format.num(double.infinity), '—');
    });
  });

  test('CalcStep.n shows a float residue below zero as 0', () {
    expect(CalcStep.n(-0.0001), '0');
    expect(CalcStep.n(-1.5), '-1.5');
  });
}
