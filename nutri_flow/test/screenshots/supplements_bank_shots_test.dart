import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/screens/supplements_bank/supplements_bank_screen.dart';
import 'package:nutri_flow/ui/form_surfaces.dart';

import '../support/fake_data.dart';
import '../support/harness.dart';
import '../support/screenshot.dart';

/// The supplements bank and its add/edit sheet, reached from the shell the
/// way a dietitian gets there: البنوك, then المكملات الغذائية.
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
    await tester.tap(find.text('المكملات الغذائية').first);
    await settle(tester);
    expect(find.byType(SupplementsBankScreen), findsOneWidget);
  }

  Finder sheetField(int i) => find
      .descendant(
        of: find.byType(EditorSheet),
        matching: find.byType(TextField),
      )
      .at(i);

  for (final (name, size, b) in [
    ('phone-light', phone, Brightness.light),
    ('phone-dark', phone, Brightness.dark),
    ('small-phone-light', smallPhone, Brightness.light),
    ('tablet-light', tablet, Brightness.light),
  ]) {
    testWidgets('supplements bank $name', (tester) async {
      await openBank(tester, size, b);
      expect(tester.takeException(), isNull);
      expect(find.text('فيتامين د'), findsOneWidget);
      expect(find.text('1000 وحدة · بعد الفطور'), findsOneWidget);
      expect(find.text('مكمّل جديد'), findsOneWidget);
      await capture(tester, 'after-supplements-$name');
    });
  }

  testWidgets('search by name, no results, clear', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.enterText(find.byType(TextField), 'مغني');
    await settle(tester);
    expect(find.text('مغنيسيوم'), findsOneWidget);
    expect(find.text('أوميغا 3'), findsNothing);
    await tester.enterText(find.byType(TextField), 'زنك');
    await settle(tester);
    expect(find.text('لا نتائج لـ «زنك»'), findsOneWidget);
    await capture(tester, 'after-supplements-no-results');
    await tester.tap(find.text('مسح البحث').last);
    await settle(tester);
    expect(find.text('أوميغا 3'), findsOneWidget);
  });

  testWidgets('supplements bank error', (tester) async {
    await openBank(
      tester,
      phone,
      Brightness.light,
      const FakeBehaviour(fail: true),
    );
    expect(find.text('تعذّر تحميل البيانات'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    await capture(tester, 'after-supplements-error');
  });

  testWidgets('supplements bank empty', (tester) async {
    await openBank(
      tester,
      phone,
      Brightness.light,
      const FakeBehaviour(noSupplements: true),
    );
    expect(find.text('لا مكملات غذائية بعد'), findsOneWidget);
    expect(find.text('إضافة أول مكمّل'), findsOneWidget);
    await capture(tester, 'after-supplements-empty');
  });

  testWidgets('delete from the row menu confirms by name', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.tap(find.byTooltip('خيارات مكمّل أوميغا 3'));
    await settle(tester);
    await capture(tester, 'after-supplements-row-menu');
    await tester.tap(find.text('حذف المكمّل'));
    await settle(tester);
    expect(find.text('حذف مكمّل «أوميغا 3»؟'), findsOneWidget);
    await capture(tester, 'after-supplements-delete-confirm');
    await tester.tap(find.text('حذف المكمّل').last);
    await settle(tester);
    expect(find.text('أوميغا 3'), findsNothing);
    expect(find.text('حُذف مكمّل أوميغا 3.'), findsOneWidget);
  });

  for (final (name, size, b) in [
    ('phone-light', phone, Brightness.light),
    ('phone-dark', phone, Brightness.dark),
    ('small-phone-light', smallPhone, Brightness.light),
    ('tablet-light', tablet, Brightness.light),
  ]) {
    testWidgets('new supplement sheet $name: validation, then add', (
      tester,
    ) async {
      await openBank(tester, size, b);
      await tester.tap(find.text('مكمّل جديد'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(EditorSheet), findsOneWidget);
      expect(find.text('إضافة المكمّل'), findsOneWidget);
      await capture(tester, 'after-supplements-sheet-new-$name');

      await tester.tap(find.text('إضافة المكمّل'));
      await settle(tester);
      expect(find.text('هذا الحقل مطلوب.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await capture(tester, 'after-supplements-sheet-validation-$name');

      await tester.enterText(sheetField(0), 'زنك');
      await tester.enterText(sheetField(1), '15 ملغ');
      await tester.enterText(sheetField(2), 'مع العشاء');
      await settle(tester);
      await tester.tap(find.text('إضافة المكمّل'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(EditorSheet), findsNothing);
      expect(find.text('زنك'), findsOneWidget);
      expect(find.text('15 ملغ · مع العشاء'), findsOneWidget);
      expect(find.text('أُضيف زنك.'), findsOneWidget);
    });
  }

  testWidgets('edit a supplement from its row', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.tap(find.text('مغنيسيوم'));
    await settle(tester);
    expect(find.text('تعديل المكمّل'), findsOneWidget);
    expect(find.text('حفظ المكمّل'), findsOneWidget);
    await capture(tester, 'after-supplements-sheet-edit');

    await tester.enterText(sheetField(1), '400 ملغ');
    await tester.tap(find.text('حفظ المكمّل'));
    await settle(tester);
    expect(find.byType(EditorSheet), findsNothing);
    expect(find.text('400 ملغ · قبل النوم'), findsOneWidget);
    expect(find.text('200 ملغ · قبل النوم'), findsNothing);
    expect(find.text('حُفظ مغنيسيوم.'), findsOneWidget);
  });

  testWidgets('closing with unsaved changes asks first', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.tap(find.text('مكمّل جديد'));
    await settle(tester);
    await tester.enterText(sheetField(0), 'حديد');
    await settle(tester);
    await tester.tap(find.byTooltip('إغلاق'));
    await settle(tester);
    expect(find.text('تجاهل التغييرات؟'), findsOneWidget);
  });
}
