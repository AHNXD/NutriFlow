import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/ui/fields.dart';

import '../support/harness.dart';
import '../support/screenshot.dart';

/// The calculator: inputs and results on one page, a pinned result bar on
/// phones, two panes on tablet landscape.
void main() {
  setUpAll(loadAppFonts);

  Finder field(String label) => find.widgetWithText(NumberField, label);

  Future<void> openCalculator(WidgetTester tester, Brightness b) async {
    await tester.pumpWidget(testApp(b));
    await settle(tester);
    await goTo(tester, 'الآلة الحاسبة');
  }

  Future<void> enterBody(
    WidgetTester tester, {
    String age = '35',
    String height = '175',
    String weight = '80',
  }) async {
    await tester.enterText(field('العمر'), age);
    await tester.enterText(field('الطول'), height);
    await tester.enterText(field('الوزن'), weight);
    await settle(tester);
  }

  for (final (name, size, b) in [
    ('phone-light', phone, Brightness.light),
    ('phone-dark', phone, Brightness.dark),
    ('small-phone-light', smallPhone, Brightness.light),
    ('tablet-light', tablet, Brightness.light),
    ('tablet-dark', tablet, Brightness.dark),
  ]) {
    testWidgets('calculator $name', (tester) async {
      setWindow(tester, size);
      await openCalculator(tester, b);
      expect(tester.takeException(), isNull);
      expect(
        find.text('أدخل العمر والطول والوزن لعرض النتائج'),
        findsWidgets,
        reason: 'before the body is entered, the page says what to enter',
      );
      await capture(tester, 'after-$name-calculator-empty');

      await enterBody(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('سعرات الثبات'), findsWidgets);
      await capture(tester, 'after-$name-calculator');
    });
  }

  testWidgets('phone: the result bar scrolls to the full results', (
    tester,
  ) async {
    setWindow(tester, phone);
    await openCalculator(tester, Brightness.light);
    await enterBody(tester);

    // The bar is the last thing on the page; its macro labels come last.
    await tester.tap(find.text('دهون').last);
    await settle(tester);
    expect(find.text('مقارنة الطريقتين'), findsOneWidget);
    await capture(tester, 'after-phone-calculator-results');

    // The header action sits at the top of the page.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 4000));
    await settle(tester);
    await tester.tap(find.byTooltip('إظهار تفاصيل كل الحسابات'));
    await settle(tester);
    await tester.tap(find.text('دهون').last);
    await settle(tester);
    // Off-screen slivers are not built, so count only what scrolled in.
    expect(find.text('إخفاء التفاصيل'), findsWidgets);
    expect(find.textContaining('6.25×175'), findsOneWidget);
    await capture(tester, 'after-phone-calculator-steps');
    expect(tester.takeException(), isNull);
  });

  testWidgets('small phone: results and exchanges fit', (tester) async {
    setWindow(tester, smallPhone);
    await openCalculator(tester, Brightness.light);
    await enterBody(tester);
    await tester.tap(find.text('دهون').last);
    await settle(tester);
    await tester.scrollUntilVisible(
      find.text('كيف تم توزيع الحصص؟'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);
    expect(tester.takeException(), isNull);
    await capture(tester, 'after-small-phone-calculator-exchanges');
  });

  testWidgets('out-of-range age shows the range on leaving the field', (
    tester,
  ) async {
    setWindow(tester, phone);
    await openCalculator(tester, Brightness.light);
    await tester.enterText(field('العمر'), '150');
    await tester.enterText(field('الطول'), '175');
    await settle(tester);
    expect(find.text('أدخل رقمًا من 0 إلى 120.'), findsOneWidget);
    await capture(tester, 'after-phone-calculator-validation');
  });

  testWidgets('a child switches to the paediatric path', (tester) async {
    setWindow(tester, phone);
    await openCalculator(tester, Brightness.light);
    await enterBody(tester, age: '8', height: '128', weight: '26');
    expect(find.text('مستوى النشاط (معامل PA)'), findsOneWidget);
    expect(find.textContaining('IOM EER'), findsWidgets);
    await capture(tester, 'after-phone-calculator-child');
  });

  testWidgets('a goal pins the target and shows its weekly effect', (
    tester,
  ) async {
    setWindow(tester, phone);
    await openCalculator(tester, Brightness.light);
    await enterBody(tester);
    await tester.scrollUntilVisible(
      find.text('نزول تدريجي (−250)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);
    await tester.tap(find.text('نزول تدريجي (−250)'));
    await settle(tester);
    expect(find.text('السعرات المستهدفة'), findsWidgets);
    expect(find.text('العودة لسعرات الثبات'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('العودة لسعرات الثبات'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);
    await capture(tester, 'after-phone-calculator-goal');
  });

  testWidgets('tablet: every step open in the results pane', (tester) async {
    setWindow(tester, tablet);
    await openCalculator(tester, Brightness.light);
    await enterBody(tester);
    await tester.tap(find.byTooltip('إظهار تفاصيل كل الحسابات'));
    await settle(tester);
    expect(find.text('إخفاء التفاصيل'), findsNWidgets(3));
    expect(tester.takeException(), isNull);
    await capture(tester, 'after-tablet-calculator-steps');
  });
}
