import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/nutrition/energy_calculator.dart';
import 'package:nutri_flow/features/calculator/calculator_screen.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/charts/bars.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

import '../../support/app_harness.dart';

const _use = 'استخدمها في خطة';

InkButton _useButton(WidgetTester tester) => tester.widget<InkButton>(
  find.ancestor(of: find.text(_use), matching: find.byType(InkButton)),
);

Future<void> _open(
  WidgetTester tester, {
  required Patient patient,
  required double weightKg,
}) async {
  setWindow(tester, phone);
  setLook(tester);
  await tester.pumpWidget(
    inkApp(
      home: CalculatorScreen(
        patient: patient,
        latestWeight: (on: DateTime(2026, 11, 2), value: weightKg),
      ),
    ),
  );
  await settleInk(tester);
}

final _sara = Patient(
  id: 'p1',
  fullName: 'سارة أحمد',
  sex: PatientSex.female,
  birthDate: DateTime(1990),
  heightCm: 165,
);

Finder get _targetField => find.descendant(
  of: find.widgetWithText(InkStepper, 'السعرات المستهدفة'),
  matching: find.byType(TextField),
);

Future<void> _typeTarget(WidgetTester tester, String kcal) async {
  await tester.scrollUntilVisible(
    find.text('إدخال رقم مخصص'),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(find.text('إدخال رقم مخصص'));
  await settleInk(tester);
  await tester.tap(find.text('إدخال رقم مخصص'));
  await settleInk(tester);
  await tester.enterText(_targetField, kcal);
  await settleInk(tester);
}

Future<void> _tapVisible(
  WidgetTester tester,
  Finder finder, {
  bool up = false,
}) async {
  await tester.scrollUntilVisible(
    finder,
    up ? -200 : 200,
    scrollable: find.byType(Scrollable).first,
  );
  await settleInk(tester);
  await tester.tap(finder);
  await settleInk(tester);
}

InkChip _chip(WidgetTester tester, String label) =>
    tester.widget<InkChip>(find.widgetWithText(InkChip, label));

void main() {
  setUpAll(loadInkFonts);

  testWidgets('a target below what a plan can store is blocked with the '
      'reason', (tester) async {
    await _open(tester, patient: _sara, weightKg: 70);
    await _typeTarget(tester, '400');

    expect(_useButton(tester).onPressed, isNull);
    expect(
      find.text('السعرات المستهدفة يجب أن تكون بين 500 و10000 لتُحفظ في خطة.'),
      findsOneWidget,
    );
  });

  testWidgets('a macro above what a plan can store is blocked with the '
      'reason', (tester) async {
    await _open(tester, patient: _sara, weightKg: 70);
    await _typeTarget(tester, '9000');
    expect(_useButton(tester).onPressed, isNotNull);

    // 9000 kcal at 50% carbohydrate is 1125 g of carbohydrate a day.
    final ar = lookupAppLocalizations(const Locale('ar'));
    for (final tip in [
      'زيادة ${Macro.carbs.label(ar)}',
      'إنقاص ${Macro.fat.label(ar)}',
    ]) {
      for (var i = 0; i < 2; i++) {
        await _tapVisible(tester, find.byTooltip(tip));
      }
    }
    expect(find.text('المجموع 100٪'), findsOneWidget);

    expect(_useButton(tester).onPressed, isNull);
    expect(
      find.text('كل ماكرو يجب ألا يتجاوز 1000 غ يوميًا لتُحفظ في خطة.'),
      findsOneWidget,
    );
  });

  testWidgets('an infant under one year is calculated', (tester) async {
    await _open(
      tester,
      patient: Patient(
        id: 'p2',
        fullName: 'رضيعة',
        sex: PatientSex.female,
        birthDate: DateTime.now().subtract(const Duration(days: 240)),
        heightCm: 68,
      ),
      weightKg: 8,
    );

    expect(find.text('أدخل العمر والطول والوزن'), findsNothing);
    expect(_useButton(tester).onPressed, isNotNull);
  });

  testWidgets('the method comparison uses the activity level that is shown', (
    tester,
  ) async {
    final now = DateTime.now();
    await _open(
      tester,
      patient: Patient(
        id: 'p3',
        fullName: 'ريم',
        sex: PatientSex.female,
        birthDate: DateTime(now.year - 10),
        heightCm: 140,
      ),
      weightKg: 35,
    );
    tester
        .widget<InkScale<ChildActivity>>(find.byType(InkScale<ChildActivity>))
        .onChanged(ChildActivity.veryActive);
    await settleInk(tester);

    // Henry, girls 10-18: 0.0393(35) + 1.04(1.40) + 1.93 = 4.7615 MJ
    // = 1138.0 kcal, times 1.725 for "عالي الحركة" = 1963 (not 1764, the
    // hidden adult default of 1.55).
    await tester.scrollUntilVisible(
      find.byType(InkGroup),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.descendant(
        of: find.byType(InkGroup).first,
        matching: find.text('1963'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the carb portion follows the method after a switch, and the '
      'caption shows the portion in use', (tester) async {
    await _open(tester, patient: _sara, weightKg: 70);

    await _tapVisible(tester, find.text('20 غ'));
    await tester.scrollUntilVisible(
      find.textContaining('حصة الكارب'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('حصة الكارب 20 غ'), findsOneWidget);

    await _tapVisible(tester, find.text('10 غ'));
    await _tapVisible(tester, find.text('مرجع بريطاني · SACN'), up: true);
    await tester.scrollUntilVisible(
      find.text('حسب الطريقة (10 غ)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(_chip(tester, 'حسب الطريقة (10 غ)').selected, isTrue);

    await _tapVisible(tester, find.text('مرجع أمريكي · IOM'), up: true);
    expect(find.textContaining('حصة الكارب 15 غ'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('حسب الطريقة (15 غ)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(_chip(tester, 'حسب الطريقة (15 غ)').selected, isTrue);
  });

  testWidgets('a zero calorie target cannot be used in a plan', (tester) async {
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
    expect(_useButton(tester).onPressed, isNotNull);

    // To the top of the page, clear of the pinned "Use in a plan" bar.
    await tester.scrollUntilVisible(
      find.text('إدخال رقم مخصص'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('إدخال رقم مخصص'));
    await settleInk(tester);
    await tester.tap(find.text('إدخال رقم مخصص'));
    await settleInk(tester);
    final target = find.descendant(
      of: find.ancestor(
        of: find.text('السعرات المستهدفة'),
        matching: find.byType(Column),
      ),
      matching: find.byType(TextField),
    );
    await tester.enterText(target.first, '0');
    await settleInk(tester);

    expect(_useButton(tester).onPressed, isNull);
    // The exchanges say why, rather than blaming the macro split.
    final why = find.text('أدخل سعرات مستهدفة أكبر من صفر.');
    await tester.scrollUntilVisible(
      why,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(why, findsOneWidget);
    expect(find.text('صحّح نسب الماكروز ليصبح مجموعها 100٪.'), findsNothing);
  });
}
