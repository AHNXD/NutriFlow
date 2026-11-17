import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/features/plan_builder/plan_sheets.dart';

import '../../support/app_harness.dart';

/// Opens [open] from a button, before anything has loaded the plan.
class _Opener extends StatelessWidget {
  const _Opener(this.open);

  final void Function(BuildContext context) open;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TextButton(
        onPressed: () => open(context),
        child: const Text('open'),
      ),
    ),
  );
}

bool _ticked(WidgetTester tester, String title) => tester
    .widget<CheckboxListTile>(
      find.ancestor(
        of: find.text(title),
        matching: find.byType(CheckboxListTile),
      ),
    )
    .value!;

void main() {
  setUpAll(loadInkFonts);

  testWidgets('drinks opened while the plan loads keep its drinks', (
    tester,
  ) async {
    setWindow(tester, phone);
    await tester.pumpWidget(
      inkApp(
        fakes: const FakeBehaviour(latency: Duration(milliseconds: 300)),
        home: _Opener(
          (context) =>
              unawaited(showDrinksSheet(context, planId: samplePlanId)),
        ),
      ),
    );
    await settleInk(tester);
    await tester.tap(find.text('open'));
    await tester.pump();
    await settleInk(tester);

    // The sample plan has d1 and d2; d3 is not chosen.
    expect(_ticked(tester, 'ماء بالليمون والنعناع'), isTrue);
    expect(_ticked(tester, 'شاي أخضر'), isTrue);
    expect(_ticked(tester, 'يانسون دافئ'), isFalse);
    expect(find.text('حفظ (2)'), findsOneWidget);
  });

  testWidgets('allowed and forbidden opened while the plan loads keep its '
      'items', (tester) async {
    setWindow(tester, phone);
    await tester.pumpWidget(
      inkApp(
        fakes: const FakeBehaviour(latency: Duration(milliseconds: 300)),
        home: _Opener(
          (context) =>
              unawaited(showFoodListsSheet(context, planId: samplePlanId)),
        ),
      ),
    );
    await settleInk(tester);
    await tester.tap(find.text('open'));
    await tester.pump();
    await settleInk(tester);

    // f1 and f2 are allowed items chosen in the sample plan.
    expect(find.textContaining('المختار 2 من'), findsOneWidget);
  });
}
