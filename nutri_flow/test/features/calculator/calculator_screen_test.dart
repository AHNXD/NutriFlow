import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/features/calculator/calculator_screen.dart';
import 'package:nutri_flow/widgets/buttons.dart';

import '../../support/app_harness.dart';

const _use = 'استخدمها في خطة';

InkButton _useButton(WidgetTester tester) => tester.widget<InkButton>(
  find.ancestor(of: find.text(_use), matching: find.byType(InkButton)),
);

void main() {
  setUpAll(loadInkFonts);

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
          latestWeightKg: 70,
        ),
      ),
    );
    await settleInk(tester);
    expect(_useButton(tester).onPressed, isNotNull);

    // To the top of the page, clear of the pinned "Use in a plan" bar.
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
