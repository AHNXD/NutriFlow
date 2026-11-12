import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/screens/exchange_bank/exchange_bank_screen.dart';
import 'package:nutri_flow/screens/exchange_bank/exchange_food_form_screen.dart';

import '../support/fake_data.dart';
import '../support/harness.dart';
import '../support/screenshot.dart';

/// The exchange bank and its add/edit form, reached from the shell the way
/// a dietitian gets there: البنوك, then بنك الحصص.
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
    await tester.tap(find.text('بنك الحصص').first);
    await settle(tester);
    expect(find.byType(ExchangeBankScreen), findsOneWidget);
  }

  /// The form's fields in order: name, measure, weight, six counts, notes.
  Finder field(int i) => find
      .descendant(
        of: find.byType(ExchangeFoodFormScreen),
        matching: find.byType(TextField),
      )
      .at(i);

  for (final (name, size, b) in [
    ('phone-light', phone, Brightness.light),
    ('phone-dark', phone, Brightness.dark),
    ('small-phone-light', smallPhone, Brightness.light),
    ('tablet-light', tablet, Brightness.light),
  ]) {
    testWidgets('exchange bank $name', (tester) async {
      await openBank(tester, size, b);
      expect(tester.takeException(), isNull);
      expect(find.text('خبز عربي'), findsOneWidget);
      expect(find.text('نصف رغيف · 60 غ\n2 نشويات'), findsOneWidget);
      expect(
        find.text('قطعة بحجم كف اليد · 90 غ\n3 بروتين · 0.5 دهون'),
        findsOneWidget,
      );
      expect(find.text('صنف جديد'), findsOneWidget);
      await capture(tester, 'after-exchange-$name');
    });
  }

  testWidgets('search by name, no results, clear', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.enterText(find.byType(TextField), 'حليب');
    await settle(tester);
    expect(find.text('حليب خالي الدسم'), findsOneWidget);
    expect(find.text('تفاحة'), findsNothing);
    await tester.enterText(find.byType(TextField), 'عدس');
    await settle(tester);
    expect(find.text('لا نتائج لـ «عدس»'), findsOneWidget);
    await capture(tester, 'after-exchange-no-results');
    await tester.tap(find.text('مسح البحث').last);
    await settle(tester);
    expect(find.text('تفاحة'), findsOneWidget);
  });

  testWidgets('exchange bank error', (tester) async {
    await openBank(
      tester,
      phone,
      Brightness.light,
      const FakeBehaviour(fail: true),
    );
    expect(find.text('تعذّر تحميل البيانات'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    await capture(tester, 'after-exchange-error');
  });

  testWidgets('exchange bank empty', (tester) async {
    await openBank(
      tester,
      phone,
      Brightness.light,
      const FakeBehaviour(noExchangeFoods: true),
    );
    expect(find.text('لا أصناف في بنك الحصص بعد'), findsOneWidget);
    expect(find.text('إضافة أول صنف'), findsOneWidget);
    await capture(tester, 'after-exchange-empty');
  });

  testWidgets('delete from the row menu confirms by name', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.tap(find.byTooltip('خيارات صنف أرز مطبوخ'));
    await settle(tester);
    await capture(tester, 'after-exchange-row-menu');
    await tester.tap(find.text('حذف الصنف'));
    await settle(tester);
    expect(find.text('حذف صنف «أرز مطبوخ»؟'), findsOneWidget);
    await capture(tester, 'after-exchange-delete-confirm');
    await tester.tap(find.text('حذف الصنف').last);
    await settle(tester);
    expect(find.text('أرز مطبوخ'), findsNothing);
    expect(find.text('حُذف صنف أرز مطبوخ.'), findsOneWidget);
  });

  for (final (name, size, b) in [
    ('phone-light', phone, Brightness.light),
    ('phone-dark', phone, Brightness.dark),
    ('small-phone-light', smallPhone, Brightness.light),
    ('tablet-light', tablet, Brightness.light),
  ]) {
    testWidgets('new food form $name: validation, then add', (tester) async {
      await openBank(tester, size, b);
      await tester.tap(find.text('صنف جديد'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('إضافة الصنف'), findsOneWidget);
      await capture(tester, 'after-exchange-form-new-$name');

      await tester.tap(find.text('إضافة الصنف'));
      await settle(tester);
      expect(find.text('هذا الحقل مطلوب.'), findsOneWidget);
      expect(find.text('أدخل حصة واحدة على الأقل.'), findsOneWidget);
      await tester.dragUntilVisible(
        find.text('أدخل حصة واحدة على الأقل.'),
        find.byType(SingleChildScrollView).first,
        const Offset(0, -200),
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
      await capture(tester, 'after-exchange-form-validation-$name');

      await tester.enterText(field(0), 'بطاطا مسلوقة');
      await tester.enterText(field(1), 'حبة متوسطة');
      await tester.enterText(field(2), '100');
      // Starch is the fourth group: fields 3–8 are milk … fat.
      await tester.enterText(field(6), '1.5');
      await settle(tester);
      expect(find.textContaining('≈'), findsOneWidget);
      await capture(tester, 'after-exchange-form-filled-$name');
      await tester.tap(find.text('إضافة الصنف'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(ExchangeBankScreen), findsOneWidget);
      expect(find.text('بطاطا مسلوقة'), findsOneWidget);
      expect(find.text('حبة متوسطة · 100 غ\n1.5 نشويات'), findsOneWidget);
    });
  }

  testWidgets('edit a food from its row keeps its counts', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.tap(find.text('صدر دجاج'));
    await settle(tester);
    expect(find.text('تعديل الصنف'), findsOneWidget);
    expect(find.text('حفظ الصنف'), findsOneWidget);
    expect(find.text('مشوي أو مسلوق، بلا جلد.'), findsOneWidget);
    await capture(tester, 'after-exchange-form-edit');

    await tester.enterText(field(7), '4');
    await tester.enterText(field(8), '');
    await settle(tester);
    await tester.tap(find.text('حفظ الصنف'));
    await settle(tester);
    expect(find.text('قطعة بحجم كف اليد · 90 غ\n4 بروتين'), findsOneWidget);
  });

  testWidgets('leaving with unsaved changes asks first', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.tap(find.text('صنف جديد'));
    await settle(tester);
    await tester.enterText(field(0), 'عدس مطبوخ');
    await settle(tester);
    await tester.tap(find.text('إلغاء'));
    await settle(tester);
    expect(find.text('تجاهل التغييرات؟'), findsOneWidget);
  });
}
