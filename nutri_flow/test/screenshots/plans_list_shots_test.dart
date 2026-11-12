import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_data.dart';
import '../support/harness.dart';
import '../support/screenshot.dart';

/// The plans list and the new-plan form.
void main() {
  setUpAll(loadAppFonts);

  for (final (name, size, b) in [
    ('phone-light', phone, Brightness.light),
    ('phone-dark', phone, Brightness.dark),
    ('small-phone-light', smallPhone, Brightness.light),
    ('tablet-light', tablet, Brightness.light),
  ]) {
    testWidgets('plans list $name', (tester) async {
      setWindow(tester, size);
      await tester.pumpWidget(testApp(b));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('سارة أحمد'), findsOneWidget);
      expect(find.text('14 يومًا · 4 نوفمبر'), findsOneWidget);
      await capture(tester, 'after-$name-plans');
    });
  }

  testWidgets('search folds spelling and offers to clear', (tester) async {
    setWindow(tester, phone);
    await tester.pumpWidget(testApp(Brightness.light));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'ساره');
    await settle(tester);
    expect(find.text('سارة أحمد'), findsOneWidget);
    expect(find.text('محمد خالد'), findsNothing);
    await tester.enterText(find.byType(TextField), 'زينب');
    await settle(tester);
    expect(find.text('لا نتائج لـ «زينب»'), findsOneWidget);
    await capture(tester, 'after-phone-plans-no-results');
    await tester.tap(find.text('مسح البحث').last);
    await settle(tester);
    expect(find.text('محمد خالد'), findsOneWidget);
  });

  testWidgets('plans list loading and error', (tester) async {
    setWindow(tester, phone);
    await tester.pumpWidget(
      testApp(Brightness.light, fakes: const FakeBehaviour(fail: true)),
    );
    await settle(tester);
    expect(find.text('تعذّر تحميل البيانات'), findsOneWidget);
    await capture(tester, 'after-phone-plans-error');
  });

  testWidgets('new plan form: defaults, prefill, validation, create', (
    tester,
  ) async {
    setWindow(tester, phone);
    await tester.pumpWidget(testApp(Brightness.light));
    await settle(tester);
    await tester.tap(find.text('خطة جديدة'));
    await settle(tester);
    expect(
      find.text('د. لينا مراد'),
      findsOneWidget,
      reason: 'prefilled from the profile',
    );
    await capture(tester, 'after-phone-new-plan');

    await tester.tap(find.text('إنشاء الخطة'));
    await settle(tester);
    expect(find.text('هذا الحقل مطلوب.'), findsOneWidget);
    await capture(tester, 'after-phone-new-plan-validation');

    await tester.enterText(find.byType(TextField).first, 'زينب علي');
    await tester.tap(find.byTooltip('زيادة').first);
    await tester.tap(find.text('إنشاء الخطة'));
    await settle(tester);
    expect(find.text('زينب علي'), findsWidgets, reason: 'opened the new plan');
    expect(find.textContaining('8 أيام'), findsOneWidget);
  });
}
