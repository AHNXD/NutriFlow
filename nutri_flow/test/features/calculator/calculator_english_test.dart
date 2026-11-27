import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/features/calculator/calculator_screen.dart';
import 'package:nutri_flow/theme/appearance.dart';

import '../../support/app_harness.dart';

/// The calculator in English: it reads left to right, in English, with the
/// working shown.
void main() {
  setUpAll(loadInkFonts);

  final english = initialAppearanceProvider.overrideWithValue(
    const Appearance(language: AppLanguage.english),
  );

  testWidgets('the calculator reads in English, LTR', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(
        home: CalculatorScreen(
          patient: Patient(
            id: 'p1',
            fullName: 'Sara Ahmed',
            sex: PatientSex.female,
            birthDate: DateTime(1990),
            heightCm: 165,
          ),
          latestWeight: (on: DateTime(2026, 11, 2), value: 70),
        ),
        overrides: [english],
      ),
    );
    await settleInk(tester);
    expect(
      Directionality.of(tester.element(find.byType(CalculatorScreen))),
      TextDirection.ltr,
    );
    expect(find.text('Quick calculation'), findsOneWidget);
    expect(find.text('For Sara Ahmed'), findsOneWidget);
    expect(find.text('American reference · IOM'), findsOneWidget);
    expect(find.text('Use in a plan'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byTooltip('Increase Carbs'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Total 100%'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Show the working'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settleInk(tester);
    await tester.tap(find.text('Show the working'));
    await settleInk(tester);
    expect(find.text('Hide the working'), findsOneWidget);
    await capture(tester, 'en-calculator');
    expect(tester.takeException(), isNull);
  });
}
