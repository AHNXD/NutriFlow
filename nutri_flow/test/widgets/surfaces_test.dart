import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/theme/ink_theme.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

void main() {
  testWidgets('a labelled row stays pressable by a screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildInkTheme(Brightness.light),
        home: Scaffold(
          body: InkRow(
            title: 'سارة أحمد',
            subtitle: '32 سنة',
            semanticLabel: 'سارة أحمد، 32 سنة',
            onTap: () => taps++,
          ),
        ),
      ),
    );
    final node = tester.getSemantics(
      find.bySemanticsLabel('سارة أحمد، 32 سنة'),
    );
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    tester.semantics.tap(find.semantics.byLabel('سارة أحمد، 32 سنة'));
    await tester.pump();
    expect(taps, 1);
    semantics.dispose();
  });
}
