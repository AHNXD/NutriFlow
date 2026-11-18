import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/features/plans/new_plan_sheet.dart';
import 'package:nutri_flow/routing/app_shell.dart';
import 'package:nutri_flow/theme/appearance.dart';

import '../../support/app_harness.dart';

/// The plans list and the new plan sheet in English, left to right.
void main() {
  setUpAll(loadInkFonts);

  final english = initialAppearanceProvider.overrideWithValue(
    const Appearance(language: AppLanguage.english),
  );

  testWidgets('the plans list reads in English, LTR', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(
        home: const AppShell(initial: AppTab.plans),
        overrides: [english],
      ),
    );
    await settleInk(tester);
    expect(
      Directionality.of(tester.element(find.byType(AppShell))),
      TextDirection.ltr,
    );
    expect(find.text('Search by patient name'), findsOneWidget);
    await capture(tester, 'en-plans');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the new plan sheet reads in English', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    const page = Key('page');
    await tester.pumpWidget(
      inkApp(
        home: const Scaffold(body: SizedBox(key: page)),
        overrides: [english],
      ),
    );
    final result = showNewPlanSheet(
      tester.element(find.byKey(page)),
      newPatient: true,
    );
    await settleInk(tester);
    expect(find.text('New patient'), findsOneWidget);
    expect(find.text('Create plan'), findsOneWidget);
    expect(find.text('Plan length'), findsOneWidget);
    expect(find.text('Intermittent fasting'), findsOneWidget);
    await capture(tester, 'en-new-plan');
    expect(tester.takeException(), isNull);
    Navigator.of(tester.element(find.text('Create plan'))).pop();
    await settleInk(tester);
    expect(await result, isNull);
  });
}
