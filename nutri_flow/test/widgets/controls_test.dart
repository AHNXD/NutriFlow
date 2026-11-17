import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/theme/ink_theme.dart';
import 'package:nutri_flow/widgets/controls.dart';

Widget _host(Widget child) => MaterialApp(
  theme: buildInkTheme(Brightness.light),
  home: Scaffold(
    body: Center(child: SizedBox(width: 320, child: child)),
  ),
);

/// A parent that owns the stepper's value, as every screen does.
class _StepperHost extends StatefulWidget {
  const _StepperHost({required this.initial, this.max = 999});
  final double? initial;
  final double max;
  @override
  State<_StepperHost> createState() => _StepperHostState();
}

class _StepperHostState extends State<_StepperHost> {
  late double? value = widget.initial;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      InkStepper(
        label: 'الوزن',
        unit: 'كغ',
        value: value,
        max: widget.max,
        onChanged: (v) => setState(() => value = v),
      ),
      // Somewhere else to move focus to.
      const TextField(key: Key('other')),
    ],
  );
}

double? _valueOf(WidgetTester tester) =>
    tester.state<_StepperHostState>(find.byType(_StepperHost)).value;

void main() {
  group('InkStepper hold-to-repeat', () {
    testWidgets('stops when the finger lifts', (tester) async {
      await tester.pumpWidget(_host(const _StepperHost(initial: 50)));
      final plus = find.bySemanticsLabel('زيادة الوزن');

      final gesture = await tester.startGesture(tester.getCenter(plus));
      // Past the long-press deadline, then a few repeats.
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      await gesture.up();
      await tester.pump();
      final released = _valueOf(tester)!;
      expect(released, greaterThan(50));

      // Nothing is touching the button any more: the value must hold.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      expect(_valueOf(tester), released);
    });

    testWidgets('a hold that reaches the limit does not resume later', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const _StepperHost(initial: 97, max: 100)));
      final plus = find.bySemanticsLabel('زيادة الوزن');
      final gesture = await tester.startGesture(tester.getCenter(plus));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      expect(_valueOf(tester), 100);
      await gesture.up();
      await tester.pump();

      // Step back below the limit: plus is enabled again, but no stale
      // repeat may push the value back up on its own.
      await tester.tap(find.bySemanticsLabel('إنقاص الوزن'));
      await tester.pump();
      expect(_valueOf(tester), 99);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      expect(_valueOf(tester), 99);
    });
  });

  testWidgets('leaving the field shows the value that was kept', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const _StepperHost(initial: 50)));
    final field = find.descendant(
      of: find.byType(InkStepper),
      matching: find.byType(TextField),
    );
    await tester.showKeyboard(field);
    await tester.enterText(field, '5000');
    await tester.pump();
    expect(_valueOf(tester), 999, reason: 'reported clamped to max');

    await tester.tap(find.byKey(const Key('other')));
    await tester.pump();
    expect(tester.widget<TextField>(field).controller!.text, '999');
  });

  testWidgets('screen readers can press icon-only controls', (tester) async {
    final semantics = tester.ensureSemantics();
    int? picked;
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _StepperHost(initial: 50),
            InkScale<int>(
              steps: const [(1, '1', 'خامل'), (2, '2', 'نشيط')],
              selected: 1,
              onChanged: (v) => picked = v,
              semanticLabel: 'مستوى النشاط',
            ),
          ],
        ),
      ),
    );

    for (final label in ['زيادة الوزن', 'إنقاص الوزن', 'نشيط']) {
      final data = tester
          .getSemantics(find.bySemanticsLabel(label))
          .getSemanticsData();
      expect(data.hasAction(SemanticsAction.tap), isTrue, reason: label);
    }

    tester.semantics
      ..tap(find.semantics.byLabel('زيادة الوزن'))
      ..tap(find.semantics.byLabel('نشيط'));
    await tester.pump();
    expect(_valueOf(tester), 51);
    expect(picked, 2);
    semantics.dispose();
  });
}
