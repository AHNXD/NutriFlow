import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/features/patients/patient_profile_screen.dart';
import 'package:nutri_flow/routing/app_shell.dart';
import 'package:nutri_flow/theme/appearance.dart';

import '../support/app_harness.dart';

/// The shell, home, patients and a patient's profile in English: they read
/// left to right and show English text.
void main() {
  setUpAll(loadInkFonts);

  final english = initialAppearanceProvider.overrideWithValue(
    const Appearance(language: AppLanguage.english),
  );

  testWidgets('home and the create sheet read in English, LTR', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(inkApp(overrides: [english]));
    await settleInk(tester);
    expect(
      Directionality.of(tester.element(find.byType(AppShell))),
      TextDirection.ltr,
    );
    expect(find.text('Today at a glance'), findsOneWidget);
    expect(find.text('In progress'), findsOneWidget);
    expect(find.text('Calculator'), findsOneWidget);
    expect(find.text('Patients'), findsWidgets);
    await capture(tester, 'en-home');

    await tester.tap(find.byTooltip('Create'));
    await settleInk(tester);
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('Quick calculation'), findsOneWidget);
    expect(find.text('New patient'), findsOneWidget);
    await capture(tester, 'en-create');
    expect(tester.takeException(), isNull);
  });

  testWidgets('patients list reads in English', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(
        home: const AppShell(initial: AppTab.patients),
        overrides: [english],
      ),
    );
    await settleInk(tester);
    expect(find.text('Search by patient name'), findsOneWidget);
    expect(find.text('Running plan'), findsOneWidget);
    expect(find.text('Lose weight'), findsWidgets);
    await capture(tester, 'en-patients');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a patient profile reads in English', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(
        home: const PatientProfileScreen(patientId: 'pt-sara'),
        overrides: [english],
      ),
    );
    await settleInk(tester);
    expect(find.text('Needs'), findsOneWidget);
    expect(find.byTooltip('Edit patient record'), findsOneWidget);
    await capture(tester, 'en-profile');
    await tester.scrollUntilVisible(
      find.text('Measurements'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Add'), findsOneWidget);
    await capture(tester, 'en-profile-measurements');
    expect(tester.takeException(), isNull);
  });
}
