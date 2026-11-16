import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/features/calculator/calculator_screen.dart';
import 'package:nutri_flow/features/plan_builder/plan_builder_screen.dart';

import '../support/app_harness.dart';

/// Home, plan builder and calculator across the review matrix. Every
/// capture is right-to-left (the app is Arabic). Writes PNGs only with
/// --dart-define=SHOT_DIR=...
void main() {
  setUpAll(loadInkFonts);

  final looks = <(String, Size, Brightness, double)>[
    ('phone-light', phone, Brightness.light, 1),
    ('phone-dark', phone, Brightness.dark, 1),
    ('small-light', smallPhone, Brightness.light, 1),
    ('phone-large-text', phone, Brightness.light, 2),
    ('tablet-light', tablet, Brightness.light, 1),
  ];

  for (final (name, size, b, scale) in looks) {
    testWidgets('home $name', (tester) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await tester.pumpWidget(inkApp());
      await settleInk(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('نظرة اليوم'), findsOneWidget);
      expect(find.text('الحاسبة'), findsOneWidget);
      await capture(tester, 'home-$name');
    });

    testWidgets('plan builder $name', (tester) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await tester.pumpWidget(
        inkApp(home: const PlanBuilderScreen(planId: samplePlanId)),
      );
      await settleInk(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('سارة أحمد'), findsWidgets);
      await capture(tester, 'builder-$name');
    });

    testWidgets('calculator $name', (tester) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await tester.pumpWidget(inkApp(home: const CalculatorScreen()));
      await settleInk(tester);
      await capture(tester, 'calc-empty-$name');
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '34');
      await tester.enterText(fields.at(1), '165');
      await tester.enterText(fields.at(2), '72');
      FocusManager.instance.primaryFocus?.unfocus();
      await settleInk(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('سعرة يوميًا'), findsWidgets);
      await capture(tester, 'calc-$name');
    });
  }

  testWidgets('home calculator tile opens the calculator', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(inkApp());
    await settleInk(tester);
    await tester.tap(find.text('الحاسبة'));
    await settleInk(tester);
    expect(find.text('حساب سريع'), findsOneWidget);
  });

  testWidgets('plan builder, empty plan offers the template first', (
    tester,
  ) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(
        home: const PlanBuilderScreen(planId: samplePlanId),
        fakes: const FakeBehaviour(empty: true),
      ),
    );
    await settleInk(tester);
    expect(find.text('ابدأ من قالب'), findsOneWidget);
    await capture(tester, 'builder-empty-phone-light');
  });

  testWidgets('home error and create sheet', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(inkApp(fakes: const FakeBehaviour(fail: true)));
    await settleInk(tester);
    expect(find.text('تعذّر تحميل الخطط'), findsOneWidget);
    await capture(tester, 'home-error-phone-light');
  });

  testWidgets('create sheet and new plan sheet', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(inkApp());
    await settleInk(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('^إنشاء')));
    await settleInk(tester);
    await capture(tester, 'create-sheet-phone-light');
    await tester.tap(find.text('خطة جديدة').last);
    await settleInk(tester);
    expect(find.text('لمن الخطة؟'), findsOneWidget);
    await capture(tester, 'new-plan-phone-light');
  });

  testWidgets('meal sheet', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(home: const PlanBuilderScreen(planId: samplePlanId)),
    );
    await settleInk(tester);
    await tester.tap(find.byTooltip('إضافة فطور'));
    await settleInk(tester);
    await capture(tester, 'meal-sheet-phone-light');
  });
}
