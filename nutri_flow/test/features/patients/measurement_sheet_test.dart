import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/measurement_field.dart';
import 'package:nutri_flow/core/models/measurement_kind.dart';
import 'package:nutri_flow/core/models/patient_measurement.dart';
import 'package:nutri_flow/core/nutrition/nutrition_math.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/data/repositories/patient_repository.dart';
import 'package:nutri_flow/features/patients/measurement_sheet.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart'
    show FakePatientRepository, sampleGripFieldId, sampleWristFieldId;
import 'measurement_test_kit.dart';

const _host = Key('host');
final AppLocalizations _en = lookupAppLocalizations(const Locale('en'));

Future<void> _open(
  WidgetTester tester, {
  PatientMeasurement? existing,
  void Function(PatientMeasurement?)? onClosed,
}) async {
  setWindow(tester, const Size(430, 1600));
  setLook(tester);
  await tester.pumpWidget(
    inkApp(
      home: const Scaffold(body: SizedBox.expand(key: _host)),
    ),
  );
  await settleInk(tester);
  final done = showMeasurementSheet(
    tester.element(find.byKey(_host)),
    patientId: 'pt-sara',
    existing: existing,
    recordHeightCm: 165,
  );
  unawaited(done.then((v) => onClosed?.call(v)));
  await settleInk(tester);
}

/// Sara's measurements as the fakes hold them (loaded for the sheet's
/// "earlier height").
Future<List<PatientMeasurement>> _visits(WidgetTester tester) async =>
    patientsOf(tester).storedMeasurements;

String _save() => ar.patientsSaveMeasurement;

void main() {
  setUpAll(loadInkFonts);

  group('the range a value must meet, at its boundaries', () {
    for (final k in MeasurementKind.values) {
      test(k.column, () {
        final step = k.decimals == 0 ? 1.0 : 0.1;
        String? check(double v) => measurementError(
          _en,
          Format.num(v, places: k.decimals),
          decimals: k.decimals,
          min: k.min,
          max: k.max,
          unit: k.unitLabel(_en),
        );
        expect(check(k.min), isNull, reason: 'min ${k.min}');
        expect(check(k.max), isNull, reason: 'max ${k.max}');
        expect(check(k.min - step), isNotNull, reason: 'below ${k.min}');
        expect(check(k.max + step), isNotNull, reason: 'above ${k.max}');
        expect(check(k.max + step), contains(Format.num(k.max, places: 2)));
      });
    }

    test('a whole-number value refuses decimals in words', () {
      expect(
        measurementError(
          _en,
          '120.5',
          decimals: 0,
          min: 50,
          max: 260,
          unit: 'mmHg',
        ),
        _en.measureWholeNumber,
      );
    });

    test('a field open at one end says only that end', () {
      expect(
        measurementError(_en, '2', decimals: 1, min: 5, unit: 'kg'),
        _en.measureAtLeast(_en.measureValueWithUnit('5', 'kg')),
      );
      expect(
        measurementError(_en, '20', decimals: 1, max: 10),
        _en.measureAtMost('10'),
      );
      expect(measurementError(_en, '1000', decimals: 1), isNull);
    });
  });

  group('blood pressure', () {
    test('both or neither, systolic above diastolic', () {
      String? bp(String s, String d) =>
          bloodPressureError(_en, systolic: s, diastolic: d);
      expect(bp('', ''), isNull);
      expect(bp('120', ''), _en.measureBpBoth);
      expect(bp('', '80'), _en.measureBpBoth);
      expect(bp('80', '80'), _en.measureBpOrder);
      expect(bp('70', '80'), _en.measureBpOrder);
      expect(bp('120', '80'), isNull);
    });
  });

  testWidgets('Save waits for a value: nothing typed, or notes alone, is not '
      'a measurement', (tester) async {
    await _open(tester);
    expect(buttonLabelled(tester, _save()).onPressed, isNull);
    expect(find.text(ar.patientsMeasurementEmpty), findsOneWidget);

    await typeInto(
      tester,
      find.descendant(
        of: find.byKey(const ValueKey('measure-notes')),
        matching: find.byType(TextField),
      ),
      'زيارة قصيرة',
    );
    expect(buttonLabelled(tester, _save()).onPressed, isNull);

    await typeInto(tester, valueField(MeasurementKind.waist), '88');
    expect(buttonLabelled(tester, _save()).onPressed, isNotNull);
  });

  testWidgets('a value out of range, unreadable or too precise is said in '
      'its field and blocks Save: never dropped silently', (tester) async {
    await _open(tester);
    await typeInto(tester, valueField(MeasurementKind.waist), '88');
    expect(buttonLabelled(tester, _save()).onPressed, isNotNull);

    for (final (text, message) in [
      ('0.5', ar.measureRange('1', '500', ar.unitKg)),
      ('501', ar.measureRange('1', '500', ar.unitKg)),
      ('72,5', ar.measureInvalidNumber),
      ('72.55', ar.measureTooManyDecimals(1)),
    ]) {
      await typeInto(tester, valueField(MeasurementKind.weight), text);
      expect(find.text(message), findsOneWidget, reason: text);
      expect(buttonLabelled(tester, _save()).onPressed, isNull, reason: text);
    }
    await typeInto(tester, valueField(MeasurementKind.weight), '72.5');
    expect(buttonLabelled(tester, _save()).onPressed, isNotNull);
  });

  testWidgets('BMI and the waist-to-hip ratio show as they are typed', (
    tester,
  ) async {
    await _open(tester);
    expect(find.text(ar.measureBmiNeeds), findsOneWidget);
    expect(find.text(ar.measureWhrNeeds), findsOneWidget);

    // No height typed: the latest one measured before (164.5 cm, Sara's
    // third visit) is used, and said.
    await typeInto(tester, valueField(MeasurementKind.weight), '81');
    final third = (await _visits(
      tester,
    )).firstWhere((m) => m.id == 'm-2').measuredOn;
    String bmiLine(String value, double bmi) => ar.measureCalculatedValue(
      ar.measureBmi,
      ar.measureValueWithUnit(Format.ltr(value), ar.unitBmi),
      NutritionMath.bmiBand(bmi).label(ar),
    );
    expect(find.text(bmiLine('29.9', 29.9)), findsOneWidget);
    expect(
      find.text(ar.measureBmiHeightFrom(ar.dayMonthYear(third))),
      findsOneWidget,
    );

    await typeInto(tester, valueField(MeasurementKind.height), '180');
    expect(find.text(bmiLine('25', 25)), findsOneWidget);
    expect(
      find.text(ar.measureBmiHeightFrom(ar.dayMonthYear(third))),
      findsNothing,
    );

    await typeInto(tester, valueField(MeasurementKind.waist), '85');
    await typeInto(tester, valueField(MeasurementKind.hip), '100');
    expect(
      find.text(ar.measureCalculatedPlain(ar.measureWhr, Format.ltr('0.85'))),
      findsOneWidget,
    );
  });

  testWidgets('blood pressure is a pair: one value alone, or systolic not '
      'above diastolic, is said and blocks Save', (tester) async {
    await _open(tester);
    await typeInto(tester, valueField(MeasurementKind.systolic), '120');
    expect(find.text(ar.measureBpBoth), findsOneWidget);
    expect(buttonLabelled(tester, _save()).onPressed, isNull);

    await typeInto(tester, valueField(MeasurementKind.diastolic), '125');
    expect(find.text(ar.measureBpOrder), findsOneWidget);
    expect(buttonLabelled(tester, _save()).onPressed, isNull);

    await typeInto(tester, valueField(MeasurementKind.diastolic), '80');
    expect(find.text(ar.measureBpOrder), findsNothing);
    expect(find.text(ar.measureBpBoth), findsNothing);
    expect(buttonLabelled(tester, _save()).onPressed, isNotNull);
  });

  testWidgets('a new entry saves every typed value and custom value', (
    tester,
  ) async {
    PatientMeasurement? closed;
    await _open(tester, onClosed: (v) => closed = v);
    final before = patientsOf(tester).storedMeasurements.length;
    // The archived field is not offered for a new entry.
    expect(customField(sampleWristFieldId), findsNothing);
    await typeInto(tester, valueField(MeasurementKind.weight), '80.6');
    await typeInto(tester, valueField(MeasurementKind.muscleMass), '24.1');
    await typeInto(tester, valueField(MeasurementKind.visceralFat), '9');
    await typeInto(tester, valueField(MeasurementKind.restingHr), '64');
    await typeInto(tester, customField(sampleGripFieldId), '27.5');
    await tester.ensureVisible(find.text(_save()));
    await tester.tap(find.text(_save()));
    await settleInk(tester);

    final stored = patientsOf(tester).storedMeasurements;
    expect(stored, hasLength(before + 1));
    final m = stored.last;
    expect(m.values, {
      MeasurementKind.weight: 80.6,
      MeasurementKind.muscleMass: 24.1,
      MeasurementKind.visceralFat: 9,
      MeasurementKind.restingHr: 64,
    });
    expect(m.customValues, {sampleGripFieldId: 27.5});
    expect(closed?.id, m.id);
    expect(find.text(ar.patientsMeasurementSaved), findsOneWidget);
  });

  testWidgets('a custom value outside its field range is said in its field', (
    tester,
  ) async {
    await _open(tester);
    await typeInto(tester, customField(sampleGripFieldId), '90');
    expect(find.text(ar.measureRange('5', '80', 'كغ')), findsOneWidget);
    expect(buttonLabelled(tester, _save()).onPressed, isNull);
  });

  testWidgets('a refusal from the database is said in the sheet, which '
      'stays open with what was typed', (tester) async {
    await _open(tester);
    patientsOf(tester).failNextWrite = const MeasurementFailure(
      MeasurementFailureCode.rejected,
    );
    await typeInto(tester, valueField(MeasurementKind.weight), '80.6');
    await tester.ensureVisible(find.text(_save()));
    await tester.tap(find.text(_save()));
    await settleInk(tester);
    expect(find.text(ar.measureRejected), findsOneWidget);
    expect(find.text(ar.patientsNewMeasurement), findsOneWidget);
    expect(find.text('80.6'), findsOneWidget);
  });

  testWidgets('editing keeps the entry (same id), clears what was cleared, '
      'and keeps an archived field value it already had', (tester) async {
    setWindow(tester, const Size(430, 1600));
    setLook(tester);
    await tester.pumpWidget(
      inkApp(
        home: const Scaffold(body: SizedBox.expand(key: _host)),
      ),
    );
    await settleInk(tester);
    final second = patientsOf(
      tester,
    ).storedMeasurements.firstWhere((m) => m.id == 'm-1');
    unawaited(
      showMeasurementSheet(
        tester.element(find.byKey(_host)),
        patientId: 'pt-sara',
        existing: second,
      ),
    );
    await settleInk(tester);
    expect(find.text(ar.measureSheetEdit), findsOneWidget);
    expect(find.text('83.2'), findsOneWidget);
    // The archived field shows its value, marked archived, read only.
    final wrist = find.byKey(
      const ValueKey('measure-custom-$sampleWristFieldId'),
    );
    expect(wrist, findsOneWidget);
    expect(customField(sampleWristFieldId), findsNothing);
    expect(
      find.descendant(
        of: wrist,
        matching: find.text(ar.measureArchivedLabel('محيط المعصم')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: wrist, matching: find.text(ar.measureArchivedKept)),
      findsOneWidget,
    );

    await typeInto(tester, valueField(MeasurementKind.waist), '');
    await typeInto(tester, valueField(MeasurementKind.weight), '83');
    await tester.ensureVisible(find.text(ar.measureSaveChanges));
    await tester.tap(find.text(ar.measureSaveChanges));
    await settleInk(tester);

    final stored = patientsOf(tester).storedMeasurements;
    final edited = stored.firstWhere((m) => m.id == 'm-1');
    expect(stored.where((m) => m.id == 'm-1'), hasLength(1));
    expect(edited.weightKg, 83);
    expect(edited.waistCm, isNull);
    expect(edited.customValues, {sampleWristFieldId: 16});
    expect(edited.createdAt, second.createdAt);
    expect(edited.toUpdateMap()['waist_cm'], isNull);
    expect(edited.toUpdateMap().containsKey('waist_cm'), isTrue);
    expect(find.text(ar.measureEdited), findsOneWidget);
  });

  /// Opens [id] to edit, after [before] changed the fakes (a field's
  /// range, say).
  Future<PatientMeasurement> openToEdit(
    WidgetTester tester,
    String id, {
    Future<void> Function(FakePatientRepository fakes)? before,
  }) async {
    setWindow(tester, const Size(430, 1600));
    setLook(tester);
    await tester.pumpWidget(
      inkApp(
        home: const Scaffold(body: SizedBox.expand(key: _host)),
      ),
    );
    await settleInk(tester);
    await before?.call(patientsOf(tester));
    final existing = patientsOf(
      tester,
    ).storedMeasurements.firstWhere((m) => m.id == id);
    unawaited(
      showMeasurementSheet(
        tester.element(find.byKey(_host)),
        patientId: 'pt-sara',
        existing: existing,
      ),
    );
    await settleInk(tester);
    return existing;
  }

  Future<void> saveChanges(WidgetTester tester) async {
    await tester.ensureVisible(find.text(ar.measureSaveChanges));
    await tester.tap(find.text(ar.measureSaveChanges));
    await settleInk(tester);
  }

  Future<void> changeGrip(
    FakePatientRepository fakes,
    MeasurementField Function(MeasurementField) change,
  ) async {
    final grip = fakes.storedFields.firstWhere(
      (f) => f.id == sampleGripFieldId,
    );
    await fakes.updateMeasurementField(change(grip));
  }

  testWidgets('a stored value its field no longer accepts (a narrower range) '
      'does not lock the entry, and is kept as it was', (tester) async {
    // m-3 holds grip 25.5; the field's range becomes 5..20.
    await openToEdit(
      tester,
      'm-3',
      before: (f) => changeGrip(f, (g) => g.copyWith(maxValue: 20)),
    );
    expect(find.text(ar.measureRange('5', '20', 'كغ')), findsNothing);
    await typeInto(tester, valueField(MeasurementKind.weight), '81.5');
    expect(buttonLabelled(tester, ar.measureSaveChanges).onPressed, isNotNull);
    await saveChanges(tester);
    final edited = patientsOf(
      tester,
    ).storedMeasurements.firstWhere((m) => m.id == 'm-3');
    expect(edited.weightKg, 81.5);
    expect(edited.customValues[sampleGripFieldId], 25.5);
  });

  testWidgets('a changed value is held to the field as it is now', (
    tester,
  ) async {
    await openToEdit(
      tester,
      'm-3',
      before: (f) => changeGrip(f, (g) => g.copyWith(maxValue: 20)),
    );
    await typeInto(tester, customField(sampleGripFieldId), '26');
    expect(find.text(ar.measureRange('5', '20', 'كغ')), findsOneWidget);
    expect(buttonLabelled(tester, ar.measureSaveChanges).onPressed, isNull);
  });

  testWidgets('fewer decimals on the field do not round a stored value', (
    tester,
  ) async {
    await openToEdit(
      tester,
      'm-3',
      before: (f) => changeGrip(f, (g) => g.copyWith(decimals: 0)),
    );
    // Shown as written, not rounded to the field's new decimals.
    expect(
      find.descendant(
        of: customField(sampleGripFieldId),
        matching: find.text('25.5'),
      ),
      findsOneWidget,
    );
    await typeInto(tester, valueField(MeasurementKind.weight), '81.4');
    await saveChanges(tester);
    final edited = patientsOf(
      tester,
    ).storedMeasurements.firstWhere((m) => m.id == 'm-3');
    expect(edited.customValues[sampleGripFieldId], 25.5);
  });

  testWidgets('an archived field value can be removed, and Undo keeps it', (
    tester,
  ) async {
    await openToEdit(tester, 'm-1');
    final wrist = find.byKey(
      const ValueKey('measure-custom-$sampleWristFieldId'),
    );
    final remove = find.descendant(
      of: wrist,
      matching: find.text(ar.actionRemove),
    );
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pump();
    expect(
      find.descendant(
        of: wrist,
        matching: find.text(ar.measureArchivedRemoved),
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(of: wrist, matching: find.text(ar.actionUndo)),
    );
    await tester.pump();
    await tester.tap(
      find.descendant(of: wrist, matching: find.text(ar.actionRemove)),
    );
    await tester.pump();
    await saveChanges(tester);
    final edited = patientsOf(
      tester,
    ).storedMeasurements.firstWhere((m) => m.id == 'm-1');
    expect(edited.customValues, isEmpty);
    expect(edited.weightKg, 83.2);
  });

  testWidgets('notes past the limit keep Save off', (tester) async {
    await _open(tester);
    await typeInto(tester, valueField(MeasurementKind.weight), '80');
    final notes = find.descendant(
      of: find.byKey(const ValueKey('measure-notes')),
      matching: find.byType(TextField),
    );
    await typeInto(tester, notes, 'أ' * (maxNotes + 1));
    expect(buttonLabelled(tester, _save()).onPressed, isNull);
    await typeInto(tester, notes, 'أ' * maxNotes);
    expect(buttonLabelled(tester, _save()).onPressed, isNotNull);
  });

  testWidgets('a full record says so, not that a value was refused', (
    tester,
  ) async {
    await _open(tester);
    patientsOf(tester).failNextWrite = const MeasurementFailure(
      MeasurementFailureCode.entriesFull,
    );
    await typeInto(tester, valueField(MeasurementKind.weight), '80.6');
    await tester.ensureVisible(find.text(_save()));
    await tester.tap(find.text(_save()));
    await settleInk(tester);
    expect(find.text(ar.measureEntriesFull), findsOneWidget);
    expect(find.text(ar.measureRejected), findsNothing);
  });
}
