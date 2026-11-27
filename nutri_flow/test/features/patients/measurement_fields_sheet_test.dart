import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/features/patients/measurement_fields_sheet.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart'
    show sampleGripFieldId, sampleWristFieldId;
import 'measurement_test_kit.dart';

const _host = Key('host');

Future<void> _open(WidgetTester tester) async {
  setWindow(tester, const Size(430, 1200));
  setLook(tester);
  await tester.pumpWidget(
    inkApp(
      home: const Scaffold(body: SizedBox.expand(key: _host)),
    ),
  );
  await settleInk(tester);
  unawaited(showMeasurementFieldsSheet(tester.element(find.byKey(_host))));
  await settleInk(tester);
}

Finder _formField(String key) => find.descendant(
  of: find.byKey(ValueKey('field-$key')),
  matching: find.byType(TextField),
);

void main() {
  setUpAll(loadInkFonts);

  testWidgets('lists the live fields, then the archived ones', (tester) async {
    await _open(tester);
    expect(find.text(ar.measureFieldsTitle), findsOneWidget);
    expect(find.text('قوة القبضة'), findsOneWidget);
    expect(find.text(ar.measureFieldsArchived), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('قوة القبضة')).dy <
          tester.getTopLeft(find.text('محيط المعصم')).dy,
      isTrue,
    );
    expect(find.byTooltip(ar.measureFieldRestore('محيط المعصم')), findsOne);
  });

  testWidgets('a new field is added with its unit, decimals and range', (
    tester,
  ) async {
    await _open(tester);
    await tester.tap(find.text(ar.measureFieldAdd));
    await settleInk(tester);
    await tester.enterText(_formField('name'), ' Hydration ');
    await tester.enterText(_formField('unit'), '%');
    await tester.tap(find.text('2'));
    await tester.enterText(_formField('min'), '30');
    await tester.enterText(_formField('max'), '80');
    await settleInk(tester);
    await tester.tap(find.text(ar.measureFieldSave));
    await settleInk(tester);

    final added = patientsOf(
      tester,
    ).storedFields.firstWhere((f) => f.label == 'Hydration');
    expect(added.unit, '%');
    expect(added.decimals, 2);
    expect(added.minValue, 30);
    expect(added.maxValue, 80);
    expect(added.archived, isFalse);
    // After the others.
    expect(added.sortOrder, greaterThan(1));
    expect(find.text('Hydration'), findsOneWidget);
  });

  testWidgets('the lowest must be below the highest', (tester) async {
    await _open(tester);
    await tester.tap(find.text(ar.measureFieldAdd));
    await settleInk(tester);
    await tester.enterText(_formField('name'), 'Grip L');
    await tester.enterText(_formField('min'), '50');
    await tester.enterText(_formField('max'), '40');
    await tester.tap(find.text(ar.measureFieldSave));
    await settleInk(tester);
    expect(find.text(ar.measureFieldMinBelowMax), findsOneWidget);
    expect(
      patientsOf(tester).storedFields.where((f) => f.label == 'Grip L'),
      isEmpty,
    );
  });

  testWidgets('a name another live field has is refused in the name field', (
    tester,
  ) async {
    await _open(tester);
    await tester.tap(find.text(ar.measureFieldAdd));
    await settleInk(tester);
    await tester.enterText(_formField('name'), 'قوة القبضة ');
    await tester.tap(find.text(ar.measureFieldSave));
    await settleInk(tester);
    expect(find.text(ar.measureDuplicateLabel), findsOneWidget);
    expect(find.text(ar.measureFieldNew), findsOneWidget);
  });

  testWidgets('a field is renamed in place', (tester) async {
    await _open(tester);
    await tester.tap(find.text('قوة القبضة'));
    await settleInk(tester);
    expect(find.text(ar.measureFieldEdit), findsOneWidget);
    await tester.enterText(_formField('name'), 'قبضة اليد');
    await tester.tap(find.text(ar.measureFieldSave));
    await settleInk(tester);
    final f = patientsOf(
      tester,
    ).storedFields.firstWhere((f) => f.id == sampleGripFieldId);
    expect(f.label, 'قبضة اليد');
    expect(f.unit, 'كغ');
  });

  testWidgets('archive hides a field from new entries, and it is restored '
      'from the archived list', (tester) async {
    await _open(tester);
    await tester.tap(find.byTooltip(ar.measureFieldArchive('قوة القبضة')));
    await settleInk(tester);
    bool archived(String id) =>
        patientsOf(tester).storedFields.firstWhere((f) => f.id == id).archived;
    expect(archived(sampleGripFieldId), isTrue);
    expect(find.text(ar.measureFieldArchivedDone), findsOneWidget);
    await tester.tap(find.byTooltip(ar.measureFieldRestore('قوة القبضة')));
    await settleInk(tester);
    expect(archived(sampleGripFieldId), isFalse);
    expect(find.text(ar.measureFieldRestored), findsOneWidget);

    await tester.tap(find.byTooltip(ar.measureFieldRestore('محيط المعصم')));
    await settleInk(tester);
    expect(archived(sampleWristFieldId), isFalse);
  });
}
