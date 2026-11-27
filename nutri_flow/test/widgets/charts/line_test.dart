import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/widgets/charts/line.dart';

import '../../support/app_harness.dart';

LineScene _scene({List<double>? xs, double? reference}) => LineScene(
  values: const [80, 79, 77],
  xs: xs,
  reference: reference,
  line: const Color(0xFF000000),
  fill: const Color(0xFF000000),
  dot: const Color(0xFF000000),
  grid: const Color(0xFF000000),
);

void main() {
  test('points are spaced by date when given, evenly otherwise', () {
    expect(_scene().xFractions(), [0, 0.5, 1]);
    expect(_scene(xs: const [0, 7, 28]).xFractions(), [0, 0.25, 1]);
  });

  test('mirrored, the first point sits at the right', () {
    expect(_scene(xs: const [0, 7, 28]).xFractions(mirrored: true), [
      1,
      0.75,
      0,
    ]);
  });

  test('the reference is part of the scene', () {
    expect(_scene(reference: 75), isNot(_scene(reference: 76)));
    expect(_scene(reference: 75), _scene(reference: 75));
  });

  Future<LinePainter> painted(
    WidgetTester tester,
    TextDirection direction, {
    required bool follow,
  }) async {
    await tester.pumpWidget(
      inkApp(
        home: Scaffold(
          body: Directionality(
            textDirection: direction,
            child: TrendLine(
              scene: _scene(xs: const [0, 7, 28]),
              semanticLabel: 'trend',
              followDirection: follow,
            ),
          ),
        ),
      ),
    );
    await settleInk(tester);
    return tester
            .widget<CustomPaint>(
              find.descendant(
                of: find.byType(TrendLine),
                matching: find.byType(CustomPaint),
              ),
            )
            .painter!
        as LinePainter;
  }

  testWidgets('a date chart runs in the reading direction', (tester) async {
    expect(
      (await painted(tester, TextDirection.rtl, follow: true)).mirrored,
      isTrue,
    );
    expect(
      (await painted(tester, TextDirection.ltr, follow: true)).mirrored,
      isFalse,
    );
    // The plain trend keeps its left-to-right axis in either language.
    expect(
      (await painted(tester, TextDirection.rtl, follow: false)).mirrored,
      isFalse,
    );
  });
}
