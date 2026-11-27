import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/text/number_input.dart';

void main() {
  double? value(NumberInput n) => n is NumberValue ? n.value : null;

  test('plain decimals, any keyboard digits', () {
    expect(value(NumberInput.parse('72.5', decimals: 1)), 72.5);
    expect(value(NumberInput.parse(' 72 ', decimals: 0)), 72);
    expect(value(NumberInput.parse('٧٢٫٥', decimals: 1)), 72.5);
    expect(value(NumberInput.parse('.5', decimals: 1)), 0.5);
    expect(value(NumberInput.parse('72.', decimals: 1)), 72);
  });

  test('empty is empty, never a zero', () {
    expect(NumberInput.parse('', decimals: 1), isA<NumberEmpty>());
    expect(NumberInput.parse('   ', decimals: 1), isA<NumberEmpty>());
  });

  test('what is not a plain number is refused, never dropped', () {
    for (final t in ['-5', '1e3', 'NaN', 'Infinity', '72,5', '7 2', 'abc']) {
      expect(
        NumberInput.parse(t, decimals: 1),
        isA<NumberInvalid>(),
        reason: t,
      );
    }
  });

  test('more places than the value takes are refused, not rounded', () {
    expect(NumberInput.parse('72.55', decimals: 1), isA<NumberTooPrecise>());
    expect(NumberInput.parse('72.5', decimals: 0), isA<NumberTooPrecise>());
    // Trailing zeros carry no precision.
    expect(value(NumberInput.parse('72.50', decimals: 1)), 72.5);
    expect(value(NumberInput.parse('120.0', decimals: 0)), 120);
  });
}
