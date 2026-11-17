import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_theme.dart';
import 'package:nutri_flow/widgets/buttons.dart';

Widget _host(Widget child) => MaterialApp(
  theme: buildInkTheme(Brightness.light),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('a screen reader can press an icon button', (tester) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      _host(
        InkIconButton(
          icon: InkIcons.close,
          tooltip: 'إغلاق',
          onPressed: () => taps++,
        ),
      ),
    );
    final node = tester.getSemantics(find.bySemanticsLabel('إغلاق'));
    final data = node.getSemanticsData();
    expect(data.hasAction(SemanticsAction.tap), isTrue);
    expect(data.flagsCollection.isEnabled, Tristate.isTrue);

    tester.semantics.tap(find.semantics.byLabel('إغلاق'));
    await tester.pump();
    expect(taps, 1);
    semantics.dispose();
  });

  testWidgets('a disabled icon button says so and offers no tap', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        const InkIconButton(
          icon: InkIcons.close,
          tooltip: 'إغلاق',
          onPressed: null,
        ),
      ),
    );
    final data = tester
        .getSemantics(find.bySemanticsLabel('إغلاق'))
        .getSemanticsData();
    expect(data.hasAction(SemanticsAction.tap), isFalse);
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    semantics.dispose();
  });
}
