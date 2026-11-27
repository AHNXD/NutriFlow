import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/text/ascii_digits.dart';
import 'package:nutri_flow/features/calculator/calculator_screen.dart';
import 'package:nutri_flow/features/patients/measurements_screen.dart';
import 'package:nutri_flow/features/patients/patient_profile_screen.dart';
import 'package:nutri_flow/features/plan_builder/plan_builder_screen.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/routing/app_shell.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/sheets.dart';

import '../support/app_harness.dart';

final AppLocalizations _ar = lookupAppLocalizations(const Locale('ar'));

/// Final sweep: every sheet at the largest text size and in dark mode, the
/// app under reduced motion, numeric input from an Arabic keyboard, and the
/// builder's drag-to-move. All right to left.
void main() {
  setUpAll(loadInkFonts);

  Future<void> openFromBuilder(WidgetTester tester, Finder target) async {
    await tester.pumpWidget(
      inkApp(home: const PlanBuilderScreen(planId: samplePlanId)),
    );
    await settleInk(tester);
    // Scrolls down until [target] is built. [target] matches every
    // candidate; only the first one is used, once something matches.
    bool built() => target.evaluate().isNotEmpty;

    for (var i = 0; i < 20 && !built(); i++) {
      await tester.drag(_vertical, const Offset(0, -200));
      await tester.pump();
    }
    await tester.ensureVisible(target.first);
    await settleInk(tester);
    await tester.tap(target.first, warnIfMissed: false);
    await settleInk(tester);
  }

  Future<void> closeSheet(WidgetTester tester) async {
    Navigator.of(tester.element(find.byType(InkSheetScaffold).last)).pop();
    await settleInk(tester);
  }

  for (final (look, b, scale) in [
    ('large', Brightness.light, 2.0),
    ('dark', Brightness.dark, 1.0),
    ('small-large', Brightness.light, 1.6),
  ]) {
    final size = look == 'small-large' ? smallPhone : phone;

    testWidgets('sheets: create + new plan ($look)', (tester) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await tester.pumpWidget(inkApp());
      await settleInk(tester);
      await tester.tap(find.bySemanticsLabel(RegExp('^إنشاء')));
      await settleInk(tester);
      expect(tester.takeException(), isNull);
      await capture(tester, 'sweep-create-$look');
      await tester.tap(find.text('خطة جديدة').last);
      await settleInk(tester);
      expect(tester.takeException(), isNull);
      await capture(tester, 'sweep-newplan-$look');
    });

    testWidgets('sheets: meal + extras ($look)', (tester) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await openFromBuilder(tester, find.text('إضافة'));
      expect(tester.takeException(), isNull);
      await capture(tester, 'sweep-meal-$look');
      expect(find.byType(InkSheetScaffold), findsOneWidget);
      await closeSheet(tester);
      for (final name in [
        'نمط الخطة',
        'المكملات',
        'المسموح والممنوع',
        'رسالة الختام',
      ]) {
        // Back to the top, where the extras strip is built.
        await tester.fling(
          find.byType(CustomScrollView).first,
          const Offset(0, 3000),
          4000,
        );
        await settleInk(tester);
        await tester.ensureVisible(find.text(name).first);
        await settleInk(tester);
        await tester.tap(find.text(name).first, warnIfMissed: false);
        await settleInk(tester);
        expect(tester.takeException(), isNull, reason: name);
        await capture(tester, 'sweep-$name-$look');
        expect(find.byType(InkSheetScaffold), findsOneWidget, reason: name);
        await closeSheet(tester);
      }
    });

    testWidgets('sheets: portion ($look)', (tester) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await openFromBuilder(tester, find.byTooltip(RegExp('^إضافة حصة إلى')));
      expect(find.byType(InkSheetScaffold), findsOneWidget);
      await tester.tap(find.text('نشويات'));
      await settleInk(tester);
      expect(tester.takeException(), isNull);
      await capture(tester, 'sweep-portion-$look');
      await closeSheet(tester);
    });

    testWidgets('sheets: pdf export ($look)', (tester) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await openFromBuilder(tester, find.text('PDF'));
      expect(find.byType(InkSheetScaffold), findsOneWidget);
      expect(find.text('تصدير الملف'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await capture(tester, 'sweep-pdf-export-$look');
      // A design that takes a colour, then the bottom of the sheet.
      const aurora = ValueKey('pdf-template-aurora');
      await tester.ensureVisible(find.byKey(aurora));
      await settleInk(tester);
      await tester.tap(find.byKey(aurora));
      await settleInk(tester);
      await tester.ensureVisible(find.text('الشعار كعلامة مائية'));
      await settleInk(tester);
      expect(tester.takeException(), isNull);
      await capture(tester, 'sweep-pdf-export-colours-$look');
      await closeSheet(tester);
    });

    testWidgets('patient measurements: history, sheets ($look)', (
      tester,
    ) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await tester.pumpWidget(
        inkApp(home: const PatientProfileScreen(patientId: 'pt-sara')),
      );
      await settleInk(tester);
      await tester.scrollUntilVisible(
        find.text(_ar.measureHistory),
        300,
        scrollable: _vertical,
      );
      await settleInk(tester);
      expect(tester.takeException(), isNull);
      await capture(tester, 'sweep-profile-measurements-$look');
      await tester.tap(find.text(_ar.measureHistory));
      await settleInk(tester);
      expect(find.byType(MeasurementsScreen), findsOneWidget);
      // The table is wider than the screen: it scrolls sideways (towards
      // the left, in Arabic) to its last column.
      final table = find.byKey(const ValueKey('measurement-table'));
      for (var i = 0; i < 6; i++) {
        await tester.drag(table, const Offset(300, 0), warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 100));
      }
      await settleInk(tester);
      expect(tester.takeException(), isNull);
      await capture(tester, 'sweep-measurements-table-$look');
      await tester.tap(find.text(_ar.measureViewCharts));
      await settleInk(tester);
      expect(tester.takeException(), isNull);
      await capture(tester, 'sweep-measurements-charts-$look');

      await tester.tap(find.byTooltip(_ar.measureAddVisit));
      await settleInk(tester);
      expect(find.byType(InkSheetScaffold), findsOneWidget);
      // Arabic-keyboard digits read as the number they are.
      final weight = find.descendant(
        of: find.byKey(const ValueKey('measure-weight_kg')),
        matching: find.byType(TextField),
      );
      await tester.enterText(weight, '٨١٫٥');
      await settleInk(tester);
      expect(find.text('81.5'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await capture(tester, 'sweep-measurement-sheet-$look');
      final manage = find.text(_ar.measureManageFields);
      await tester.ensureVisible(manage);
      await settleInk(tester);
      expect(tester.takeException(), isNull);
      await capture(tester, 'sweep-measurement-sheet-end-$look');
      await tester.tap(manage);
      await settleInk(tester);
      expect(find.text(_ar.measureFieldsTitle), findsOneWidget);
      expect(tester.takeException(), isNull);
      await capture(tester, 'sweep-measurement-fields-$look');
      await tester.tap(find.text(_ar.measureFieldAdd));
      await settleInk(tester);
      expect(find.text(_ar.measureFieldNew), findsOneWidget);
      expect(tester.takeException(), isNull);
      await capture(tester, 'sweep-measurement-field-form-$look');
    });

    testWidgets('food sheets ($look)', (tester) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await tester.pumpWidget(
        inkApp(home: const AppShell(initial: AppTab.food)),
      );
      await settleInk(tester);
      await tester.tap(find.bySemanticsLabel(RegExp('^إنشاء')));
      await settleInk(tester);
      await tester.tap(find.text('صنف جديد').last);
      await settleInk(tester);
      expect(tester.takeException(), isNull);
      await capture(tester, 'sweep-foodform-$look');
    });
  }

  testWidgets(
    'reduced motion: screens reach their end state with no animation',
    (tester) async {
      setWindow(tester, phone);
      setLook(tester, reduceMotion: true);
      await tester.pumpWidget(inkApp());
      // One frame plus the icon decode: no tween is left running.
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump();
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
      expect(find.text('نظرة اليوم'), findsOneWidget);
      await capture(tester, 'sweep-reduced-motion-home');
    },
  );

  testWidgets('calculator accepts Arabic-keyboard digits', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(inkApp(home: const CalculatorScreen()));
    await settleInk(tester);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '٣٤');
    await tester.enterText(fields.at(1), '١٦٥');
    await tester.enterText(fields.at(2), '٧٢٫٥');
    await settleInk(tester);
    expect(find.text('34'), findsOneWidget);
    expect(find.text('72.5'), findsOneWidget);
    expect(find.text('سعرة يوميًا'), findsWidgets);
  });

  test('asciiDigits folds digits and separators', () {
    expect(asciiDigits('١٢٣'), '123');
    expect(asciiDigits('۱۲۳'), '123');
    expect(asciiDigits('1٫5'), '1.5');
    expect(asciiDigits('1٬000'), '1000');
    const f = AsciiDigitsFormatter();
    final out = f.formatEditUpdate(
      TextEditingValue.empty,
      const TextEditingValue(
        text: '٤٥',
        selection: TextSelection.collapsed(offset: 2),
      ),
    );
    expect(out.text, '45');
  });

  testWidgets('builder: a meal dragged onto another slot moves there', (
    tester,
  ) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(home: const PlanBuilderScreen(planId: samplePlanId)),
    );
    await settleInk(tester);
    final grip = find.byTooltip(RegExp('^اسحب لنقل')).first;
    final lunch = find.text('غداء').first;
    final from = tester.getCenter(grip);
    final to = tester.getCenter(lunch);
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 50));
    for (var i = 1; i <= 10; i++) {
      await gesture.moveTo(
        Offset.lerp(from, to + const Offset(0, 30), i / 10)!,
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await settleInk(tester);
    expect(tester.takeException(), isNull);
    // The breakfast meal now sits below the lunch heading.
    await tester.scrollUntilVisible(
      find.text('بيض مسلوق مع خبز أسمر'),
      200,
      scrollable: _vertical,
    );
    final moved = tester.getCenter(find.text('بيض مسلوق مع خبز أسمر').first).dy;
    expect(moved, greaterThan(tester.getCenter(find.text('غداء').first).dy));
    await capture(tester, 'sweep-after-drag');
  });
}

/// The builder's main (vertical) scroll view.
Finder get _vertical => find
    .byWidgetPredicate(
      (w) =>
          w is Scrollable &&
          axisDirectionToAxis(w.axisDirection) == Axis.vertical,
    )
    .first;
