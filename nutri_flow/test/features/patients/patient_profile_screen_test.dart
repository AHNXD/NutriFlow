import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/measurement_kind.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/models/patient_measurement.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/features/calculator/calculator_screen.dart';
import 'package:nutri_flow/features/patients/measurement_sheet.dart';
import 'package:nutri_flow/features/patients/measurements_screen.dart';
import 'package:nutri_flow/features/patients/patient_profile_screen.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/widgets/controls.dart';

import '../../support/app_harness.dart';
import 'measurement_test_kit.dart';

Future<void> _pump(WidgetTester tester) async {
  setWindow(tester, phone);
  setLook(tester);
  await tester.pumpWidget(
    inkApp(home: const PatientProfileScreen(patientId: 'pt-sara')),
  );
  await settleInk(tester);
}

Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(
    f,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await settleInk(tester);
}

String _change(double d, String unit, {int places = 1}) =>
    ar.measureValueWithUnit(Format.signed(d, places: places), unit);

void main() {
  setUpAll(loadInkFonts);

  testWidgets('a latest value from before the latest visit says its date', (
    tester,
  ) async {
    await _pump(tester);
    final m4 = patientsOf(
      tester,
    ).storedMeasurements.firstWhere((m) => m.id == 'm-4');
    // Today's visit takes only the blood pressure.
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    await container
        .read(measurementsProvider('pt-sara').notifier)
        .add(
          PatientMeasurement(
            id: '',
            patientId: 'pt-sara',
            measuredOn: fixtureToday.add(const Duration(days: 1)),
            values: const {
              MeasurementKind.systolic: 120,
              MeasurementKind.diastolic: 80,
            },
          ),
        );
    await settleInk(tester);
    final weight = find.byKey(const ValueKey('latest-weight_kg'));
    await _scrollTo(tester, weight);
    expect(
      find.descendant(
        of: weight,
        matching: find.text(
          ar.measureMeasuredOn(ar.dayMonthYear(m4.measuredOn)),
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('values of the latest visit carry no date of their own', (
    tester,
  ) async {
    await _pump(tester);
    final weight = find.byKey(const ValueKey('latest-weight_kg'));
    await _scrollTo(tester, weight);
    final m4 = patientsOf(
      tester,
    ).storedMeasurements.firstWhere((m) => m.id == 'm-4');
    expect(
      find.text(ar.measureMeasuredOn(ar.dayMonthYear(m4.measuredOn))),
      findsNothing,
    );
  });

  testWidgets('the latest weight, BMI with its band, waist, ratio and body '
      'fat, each with its change since the last and the first visit', (
    tester,
  ) async {
    await _pump(tester);
    final weight = find.byKey(const ValueKey('latest-weight_kg'));
    await _scrollTo(tester, weight);
    final visits = patientsOf(tester).storedMeasurements;
    final first = visits.firstWhere((m) => m.id == 'm-0').measuredOn;

    expect(
      find.descendant(of: weight, matching: find.text('81')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: weight,
        matching: find.text(ar.measureSincePrevious(_change(-0.9, ar.unitKg))),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: weight,
        matching: find.text(
          ar.measureSinceFirst(_change(-3, ar.unitKg), ar.dayMonth(first)),
        ),
      ),
      findsOneWidget,
    );
    // BMI from the latest weight (81) and the latest measured height
    // (164.5, an earlier visit): 29.9, overweight.
    final bmi = find.byKey(const ValueKey('latest-bmi'));
    expect(find.descendant(of: bmi, matching: find.text('29.9')), findsOne);
    expect(
      find.descendant(of: bmi, matching: find.text(ar.coreBmiOverweight)),
      findsOneWidget,
    );
    for (final key in ['waist_cm', 'whr', 'body_fat_pct']) {
      expect(find.byKey(ValueKey('latest-$key')), findsOneWidget, reason: key);
    }
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('latest-whr')),
        matching: find.text('0.88'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('History opens every visit as a table and charts', (
    tester,
  ) async {
    await _pump(tester);
    await _scrollTo(tester, find.text(ar.measureHistory));
    await tester.tap(find.text(ar.measureHistory));
    await settleInk(tester);
    expect(find.byType(MeasurementsScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('measurement-table')), findsOneWidget);
  });

  testWidgets('Add opens the measurement sheet', (tester) async {
    await _pump(tester);
    await _scrollTo(tester, find.text(ar.patientsAddMeasurement));
    await tester.tap(find.text(ar.patientsAddMeasurement));
    await settleInk(tester);
    expect(find.byType(MeasurementSheet), findsOneWidget);
    expect(find.text(ar.patientsNewMeasurement), findsOneWidget);
  });

  testWidgets('the calculator starts from the latest measured weight and '
      'the latest measured height, from different visits, and says where '
      'each came from', (tester) async {
    await _pump(tester);
    final visits = patientsOf(tester).storedMeasurements;
    final fifth = visits.firstWhere((m) => m.id == 'm-4').measuredOn;
    final third = visits.firstWhere((m) => m.id == 'm-2').measuredOn;
    await tester.tap(find.text(ar.patientsRecalculate));
    await settleInk(tester);

    final calculator = tester.widget<CalculatorScreen>(
      find.byType(CalculatorScreen),
    );
    expect(calculator.latestWeight, (on: fifth, value: 81.0));
    expect(calculator.latestHeight, (on: third, value: 164.5));
    expect(
      find.text(ar.calculatorWeightFrom(ar.dayMonthYear(fifth))),
      findsOneWidget,
    );
    expect(
      find.text(ar.calculatorHeightFrom(ar.dayMonthYear(third))),
      findsOneWidget,
    );
    String stepperText(String label) => tester
        .widget<TextField>(
          find.descendant(
            of: find.widgetWithText(InkStepper, label),
            matching: find.byType(TextField),
          ),
        )
        .controller!
        .text;
    expect(stepperText(ar.labelWeight), '81');
    expect(stepperText(ar.labelHeight), '164.5');

    // Still editable: a typed height is the dietitian's own, no longer
    // "measured on".
    await tester.enterText(
      find.descendant(
        of: find.widgetWithText(InkStepper, ar.labelHeight),
        matching: find.byType(TextField),
      ),
      '170',
    );
    await settleInk(tester);
    expect(
      find.text(ar.calculatorHeightFrom(ar.dayMonthYear(third))),
      findsNothing,
    );
  });

  testWidgets('without a measured height the record height is used, and '
      'said', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(
        home: CalculatorScreen(
          patient: Patient(
            id: 'p1',
            fullName: 'سارة أحمد',
            sex: PatientSex.female,
            birthDate: DateTime(1990),
            heightCm: 165,
          ),
          latestWeight: (on: DateTime(2026, 11, 2), value: 70),
        ),
      ),
    );
    await settleInk(tester);
    expect(find.text(ar.calculatorHeightFromRecord), findsOneWidget);
  });
}
