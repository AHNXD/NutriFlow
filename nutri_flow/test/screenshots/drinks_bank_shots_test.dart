import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/screens/drinks_bank/drinks_bank_screen.dart';

import '../support/fake_data.dart';
import '../support/harness.dart';
import '../support/screenshot.dart';

/// The helper-drinks bank and its add/edit form, reached from the shell the
/// way a dietitian gets there: البنوك, then المشروبات المساعدة.
void main() {
  setUpAll(loadAppFonts);

  Future<void> openBank(
    WidgetTester tester,
    Size size,
    Brightness b, [
    FakeBehaviour f = const FakeBehaviour(),
  ]) async {
    setWindow(tester, size);
    await tester.pumpWidget(testApp(b, fakes: f));
    await settle(tester);
    await goTo(tester, 'البنوك');
    await tester.tap(find.text('المشروبات المساعدة').first);
    await settle(tester);
    expect(find.byType(DrinksBankScreen), findsOneWidget);
  }

  for (final (name, size, b) in [
    ('phone-light', phone, Brightness.light),
    ('phone-dark', phone, Brightness.dark),
    ('small-phone-light', smallPhone, Brightness.light),
    ('tablet-light', tablet, Brightness.light),
  ]) {
    testWidgets('drinks bank $name', (tester) async {
      await openBank(tester, size, b);
      expect(tester.takeException(), isNull);
      expect(find.text('ماء بالليمون والنعناع'), findsOneWidget);
      expect(find.text('صباحًا على الريق'), findsOneWidget);
      expect(find.text('مشروب جديد'), findsOneWidget);
      await capture(tester, 'after-drinks-$name');
    });
  }

  testWidgets('search by name, no results, clear', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.enterText(find.byType(TextField), 'شاي');
    await settle(tester);
    expect(find.text('شاي أخضر'), findsOneWidget);
    expect(find.text('يانسون دافئ'), findsNothing);
    await tester.enterText(find.byType(TextField), 'قهوة');
    await settle(tester);
    expect(find.text('لا نتائج لـ «قهوة»'), findsOneWidget);
    await capture(tester, 'after-drinks-no-results');
    await tester.tap(find.text('مسح البحث').last);
    await settle(tester);
    expect(find.text('يانسون دافئ'), findsOneWidget);
  });

  testWidgets('drinks bank error', (tester) async {
    await openBank(
      tester,
      phone,
      Brightness.light,
      const FakeBehaviour(fail: true),
    );
    expect(find.text('تعذّر تحميل البيانات'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    await capture(tester, 'after-drinks-error');
  });

  testWidgets('drinks bank empty', (tester) async {
    await openBank(
      tester,
      phone,
      Brightness.light,
      const FakeBehaviour(noDrinks: true),
    );
    expect(find.text('لا مشروبات مساعدة بعد'), findsOneWidget);
    expect(find.text('إضافة أول مشروب'), findsOneWidget);
    await capture(tester, 'after-drinks-empty');
  });

  testWidgets('delete from the row menu confirms by name', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.tap(find.byTooltip('خيارات مشروب شاي أخضر'));
    await settle(tester);
    await capture(tester, 'after-drinks-row-menu');
    await tester.tap(find.text('حذف المشروب'));
    await settle(tester);
    expect(find.text('حذف مشروب «شاي أخضر»؟'), findsOneWidget);
    await capture(tester, 'after-drinks-delete-confirm');
    await tester.tap(find.text('حذف المشروب').last);
    await settle(tester);
    expect(find.text('شاي أخضر'), findsNothing);
    expect(find.text('حُذف مشروب شاي أخضر.'), findsOneWidget);
  });

  for (final (name, size, b) in [
    ('phone-light', phone, Brightness.light),
    ('phone-dark', phone, Brightness.dark),
    ('small-phone-light', smallPhone, Brightness.light),
    ('tablet-light', tablet, Brightness.light),
  ]) {
    testWidgets('new drink form $name: validation, then add', (tester) async {
      await openBank(tester, size, b);
      await tester.tap(find.text('مشروب جديد'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('إضافة المشروب'), findsOneWidget);
      await capture(tester, 'after-drinks-form-new-$name');

      await tester.tap(find.text('إضافة المشروب'));
      await settle(tester);
      expect(find.text('هذا الحقل مطلوب.'), findsOneWidget);
      await capture(tester, 'after-drinks-form-validation-$name');

      await tester.enterText(find.byType(TextField).first, 'منقوع الكمون');
      await tester.enterText(find.byType(TextField).at(1), 'بعد العشاء');
      await settle(tester);
      await tester.tap(find.text('إضافة المشروب'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(DrinksBankScreen), findsOneWidget);
      expect(find.text('منقوع الكمون'), findsOneWidget);
      expect(find.text('بعد العشاء'), findsOneWidget);
    });
  }

  testWidgets('edit a drink from its row', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.tap(find.text('يانسون دافئ'));
    await settle(tester);
    expect(find.text('تعديل المشروب'), findsOneWidget);
    expect(find.text('حفظ المشروب'), findsOneWidget);
    await capture(tester, 'after-drinks-form-edit');

    await tester.enterText(find.byType(TextField).at(1), 'قبل النوم بنصف ساعة');
    await tester.tap(find.text('حفظ المشروب'));
    await settle(tester);
    expect(find.text('قبل النوم بنصف ساعة'), findsOneWidget);
    expect(find.text('قبل النوم'), findsNothing);
  });

  testWidgets('leaving with unsaved changes asks first', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.tap(find.text('مشروب جديد'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'كركديه');
    await settle(tester);
    await tester.tap(find.text('إلغاء'));
    await settle(tester);
    expect(find.text('تجاهل التغييرات؟'), findsOneWidget);
  });
}
