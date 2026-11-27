import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/measurement_kind.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/features/patients/measurements_screen.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/theme/appearance.dart';
import 'package:nutri_flow/widgets/charts/line.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart' show sampleGripFieldId;
import 'measurement_test_kit.dart';

Future<void> _pump(
  WidgetTester tester, {
  MeasurementsView view = MeasurementsView.table,
}) async {
  setWindow(tester, const Size(430, 1400));
  setLook(tester);
  await tester.pumpWidget(
    inkApp(
      home: MeasurementsScreen(patientId: 'pt-sara', initialView: view),
    ),
  );
  await settleInk(tester);
}

Finder _row(String id) => find.byKey(ValueKey('measurement-row-$id'));

/// Taps a row by its date, at the start of the row: the row is wider
/// than the screen, so its centre may be off it.
Future<void> _tapRow(WidgetTester tester, String id) async {
  await tester.tap(
    find.descendant(of: _row(id), matching: find.byType(Text)).first,
  );
  await settleInk(tester);
}

Finder _chart(String key) => find.byKey(ValueKey('chart-$key'));

/// "−0.9 كغ"-style change text, as the screen writes it.
String _change(double d, String unit, {int places = 1}) =>
    ar.measureValueWithUnit(Format.signed(d, places: places), unit);

void main() {
  setUpAll(loadInkFonts);

  testWidgets('at 320 pt with 2x text a value column still shows beside '
      'the dates', (tester) async {
    setWindow(tester, const Size(320, 900));
    setLook(tester, textScale: 2);
    await tester.pumpWidget(
      inkApp(home: const MeasurementsScreen(patientId: 'pt-sara')),
    );
    await settleInk(tester);
    final weight = find.descendant(of: _row('m-4'), matching: find.text('81'));
    expect(weight, findsOneWidget);
    // The cell's text box fills its column: enough of it is on screen
    // for a value at this size.
    final rect = tester.getRect(weight);
    final shown = (rect.right.clamp(0, 320) - rect.left.clamp(0, 320))
        .toDouble();
    expect(shown, greaterThanOrEqualTo(64));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the table: visits newest first, a column per measurement '
      'taken (custom fields too), units in the headers, sideways scroll', (
    tester,
  ) async {
    await _pump(tester);
    final table = tester.widget<SingleChildScrollView>(
      find.byKey(const ValueKey('measurement-table')),
    );
    expect(table.scrollDirection, Axis.horizontal);

    final tops = [
      for (final id in ['m-4', 'm-3', 'm-2', 'm-1', 'm-0'])
        tester.getTopLeft(_row(id)).dy,
    ];
    expect([...tops]..sort(), tops);

    for (final header in [
      ar.measureWithUnit(ar.measureWeight, ar.unitKg),
      ar.measureWithUnit(ar.measureBmi, ar.unitBmi),
      ar.measureWithUnit(ar.measureHeight, ar.unitCm),
      ar.measureWithUnit(ar.measureWaist, ar.unitCm),
      ar.measureWhr,
      ar.measureWithUnit(ar.measureBodyFat, ar.patientsPercentUnit),
      ar.measureWithUnit(ar.measureBloodPressure, ar.unitMmHg),
      ar.measureWithUnit('قوة القبضة', 'كغ'),
      ar.measureWithUnit(ar.measureArchivedLabel('محيط المعصم'), 'سم'),
    ]) {
      expect(find.text(header), findsOneWidget, reason: header);
    }
    // Never measured: no column.
    expect(
      find.text(ar.measureWithUnit(ar.measureNeck, ar.unitCm)),
      findsNothing,
    );
    // Blood pressure reads as one value.
    expect(
      find.descendant(
        of: _row('m-4'),
        matching: find.text(
          Format.ltr(ar.measureBloodPressureValue('118', '76')),
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a tap on a row opens that visit to edit; the change is '
      'saved to the same entry', (tester) async {
    await _pump(tester);
    await _tapRow(tester, 'm-4');
    expect(find.text(ar.measureSheetEdit), findsOneWidget);
    await typeInto(tester, valueField(MeasurementKind.weight), '80.6');
    await tester.ensureVisible(find.text(ar.measureSaveChanges));
    await tester.tap(find.text(ar.measureSaveChanges));
    await settleInk(tester);

    final stored = patientsOf(tester).storedMeasurements;
    expect(stored, hasLength(5));
    expect(stored.firstWhere((m) => m.id == 'm-4').weightKg, 80.6);
    expect(
      find.descendant(of: _row('m-4'), matching: find.text('80.6')),
      findsOneWidget,
    );
  });

  // m-2 holds no custom value; m-1 a value of the archived wrist field;
  // m-3 a grip value its field's range no longer takes (narrowed after the
  // visit). Each comes back as it was, between its neighbours.
  for (final (id, newer, older, narrow) in [
    ('m-2', 'm-3', 'm-1', false),
    ('m-1', 'm-2', 'm-0', false),
    ('m-3', 'm-4', 'm-2', true),
  ]) {
    testWidgets('a deleted visit comes back with Undo: the same entry ($id)', (
      tester,
    ) async {
      await _pump(tester);
      final fakes = patientsOf(tester);
      if (narrow) {
        final grip = fakes.storedFields.firstWhere(
          (f) => f.id == sampleGripFieldId,
        );
        await fakes.updateMeasurementField(grip.copyWith(maxValue: 20));
      }
      final before = fakes.storedMeasurements.firstWhere((m) => m.id == id);
      await _tapRow(tester, id);
      await tester.tap(find.byTooltip(ar.measureDeleteEntry));
      await settleInk(tester);
      expect(
        patientsOf(tester).storedMeasurements.map((m) => m.id),
        isNot(contains(id)),
      );
      expect(_row(id), findsNothing);
      expect(find.text(ar.patientsMeasurementDeleted), findsOneWidget);

      await tester.tap(find.text(ar.actionUndo));
      await settleInk(tester);
      expect(find.text(ar.failedUndo), findsNothing);
      final back = patientsOf(
        tester,
      ).storedMeasurements.firstWhere((m) => m.id == id);
      expect(back.createdAt, before.createdAt);
      expect(back.values, before.values);
      expect(back.customValues, before.customValues);
      if (id != 'm-2') expect(back.customValues, isNotEmpty);
      expect(_row(id), findsOneWidget);
      expect(
        tester.getTopLeft(_row(newer)).dy < tester.getTopLeft(_row(id)).dy,
        isTrue,
      );
      expect(
        tester.getTopLeft(_row(id)).dy < tester.getTopLeft(_row(older)).dy,
        isTrue,
      );
    });
  }

  testWidgets('charts: one per measurement with values, each with its '
      'latest value and the change since the last and the first visit', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text(ar.measureViewCharts));
    await settleInk(tester);

    final visits = patientsOf(tester).storedMeasurements;
    final first = visits.firstWhere((m) => m.id == 'm-0').measuredOn;
    final weight = _chart('weight_kg');
    expect(weight, findsOneWidget);
    for (final line in [
      ar.measureSincePrevious(_change(-0.9, ar.unitKg)),
      ar.measureSinceFirst(_change(-3, ar.unitKg), ar.dayMonth(first)),
    ]) {
      expect(
        find.descendant(of: weight, matching: find.text(line)),
        findsOneWidget,
        reason: line,
      );
    }
    // The target weight is the dashed level on the weight chart.
    final scene = tester
        .widget<TrendLine>(
          find.descendant(of: weight, matching: find.byType(TrendLine)),
        )
        .scene;
    expect(scene.reference, 75);
    // Spaced by date: five weekly visits.
    expect(scene.xs, [0, 7, 14, 21, 28]);

    // Hips were measured on the 1st, 3rd and 5th visits: the change since
    // the last skips the visits without it.
    final hip = _chart('hip_cm');
    await tester.scrollUntilVisible(
      hip,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.descendant(
        of: hip,
        matching: find.text(ar.measureSincePrevious(_change(-2, ar.unitCm))),
      ),
      findsOneWidget,
    );

    // A chart for the custom field, and none for what was never measured.
    final grip = _chart('custom:$sampleGripFieldId');
    await tester.scrollUntilVisible(
      grip,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(grip, findsOneWidget);
    expect(_chart('neck_cm'), findsNothing);
  });

  for (final (language, mirrored) in [
    (AppLanguage.arabic, true),
    (AppLanguage.english, false),
  ]) {
    testWidgets('the charts run in the reading direction (${language.name})', (
      tester,
    ) async {
      setWindow(tester, const Size(430, 1400));
      setLook(tester);
      await tester.pumpWidget(
        inkApp(
          home: const MeasurementsScreen(
            patientId: 'pt-sara',
            initialView: MeasurementsView.charts,
          ),
          overrides: [
            initialAppearanceProvider.overrideWithValue(
              Appearance(language: language),
            ),
          ],
        ),
      );
      await settleInk(tester);
      final painter =
          tester
                  .widget<CustomPaint>(
                    find.descendant(
                      of: find.descendant(
                        of: _chart('weight_kg'),
                        matching: find.byType(TrendLine),
                      ),
                      matching: find.byType(CustomPaint),
                    ),
                  )
                  .painter!
              as LinePainter;
      expect(painter.mirrored, mirrored);
    });
  }
}
