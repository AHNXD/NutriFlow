import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/screens/food_lists/food_lists_screen.dart';
import 'package:nutri_flow/ui/form_surfaces.dart';

import '../support/fake_data.dart';
import '../support/harness.dart';
import '../support/screenshot.dart';

/// The allowed/forbidden bank and its add/edit sheet, reached from the
/// shell the way a dietitian gets there: البنوك, then المسموح والممنوع.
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
    await tester.tap(find.text('المسموح والممنوع').first);
    await settle(tester);
    expect(find.byType(FoodListsScreen), findsOneWidget);
  }

  Finder sheetField(int i) => find
      .descendant(
        of: find.byType(EditorSheet),
        matching: find.byType(TextField),
      )
      .at(i);

  Finder sheetText(String text) =>
      find.descendant(of: find.byType(EditorSheet), matching: find.text(text));

  Finder pageSearch() => find
      .descendant(
        of: find.byType(FoodListsScreen),
        matching: find.byType(TextField),
      )
      .first;

  for (final (name, size, b) in [
    ('phone-light', phone, Brightness.light),
    ('phone-dark', phone, Brightness.dark),
    ('small-phone-light', smallPhone, Brightness.light),
    ('tablet-light', tablet, Brightness.light),
  ]) {
    testWidgets('food lists $name', (tester) async {
      await openBank(tester, size, b);
      expect(tester.takeException(), isNull);
      expect(find.text('مسموح (3)'), findsOneWidget);
      expect(find.text('ممنوع (2)'), findsOneWidget);
      expect(find.text('نشويات'), findsOneWidget);
      expect(find.text('خبز أسمر'), findsOneWidget);
      expect(find.text('المشروبات الغازية'), findsNothing);
      expect(find.text('صنف جديد'), findsOneWidget);
      await capture(tester, 'after-food-lists-$name');
    });
  }

  testWidgets('the forbidden list', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.tap(find.text('ممنوع (2)'));
    await settle(tester);
    expect(find.text('سكريات'), findsOneWidget);
    expect(find.text('المشروبات الغازية'), findsOneWidget);
    expect(find.text('خبز أسمر'), findsNothing);
    await capture(tester, 'after-food-lists-forbidden');
  });

  testWidgets('search by food or category, no results, clear', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.enterText(pageSearch(), 'شوف');
    await settle(tester);
    expect(find.text('شوفان'), findsOneWidget);
    expect(find.text('خبز أسمر'), findsNothing);
    expect(find.text('خضار'), findsNothing);
    await tester.enterText(pageSearch(), 'خضار');
    await settle(tester);
    expect(find.text('كل الخضار الورقية'), findsOneWidget);
    expect(find.text('شوفان'), findsNothing);
    await tester.enterText(pageSearch(), 'زيتون');
    await settle(tester);
    expect(find.text('لا نتائج لـ «زيتون»'), findsOneWidget);
    await capture(tester, 'after-food-lists-no-results');
    await tester.tap(find.text('مسح البحث').last);
    await settle(tester);
    expect(find.text('شوفان'), findsOneWidget);
  });

  testWidgets('food lists error', (tester) async {
    await openBank(
      tester,
      phone,
      Brightness.light,
      const FakeBehaviour(fail: true),
    );
    expect(find.text('تعذّر تحميل البيانات'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    await capture(tester, 'after-food-lists-error');
  });

  testWidgets('food lists empty', (tester) async {
    await openBank(
      tester,
      phone,
      Brightness.light,
      const FakeBehaviour(noFoodList: true),
    );
    expect(find.text('مسموح (0)'), findsOneWidget);
    expect(find.text('لا أصناف مسموحة بعد'), findsOneWidget);
    expect(find.text('إضافة صنف مسموح'), findsOneWidget);
    await capture(tester, 'after-food-lists-empty');
    await tester.tap(find.text('إضافة صنف مسموح'));
    await settle(tester);
    expect(find.byType(EditorSheet), findsOneWidget);
  });

  testWidgets('delete from the row menu confirms by name', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.tap(find.byTooltip('خيارات صنف شوفان'));
    await settle(tester);
    await capture(tester, 'after-food-lists-row-menu');
    await tester.tap(find.text('حذف الصنف'));
    await settle(tester);
    expect(find.text('حذف صنف «شوفان»؟'), findsOneWidget);
    await capture(tester, 'after-food-lists-delete-confirm');
    await tester.tap(find.text('حذف الصنف').last);
    await settle(tester);
    expect(find.text('شوفان'), findsNothing);
    expect(find.text('مسموح (2)'), findsOneWidget);
    expect(find.text('حُذف صنف شوفان.'), findsOneWidget);
  });

  for (final (name, size, b) in [
    ('phone-light', phone, Brightness.light),
    ('phone-dark', phone, Brightness.dark),
    ('small-phone-light', smallPhone, Brightness.light),
    ('tablet-light', tablet, Brightness.light),
  ]) {
    testWidgets('new food sheet $name: validation, then add', (tester) async {
      await openBank(tester, size, b);
      await tester.tap(find.text('صنف جديد'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(EditorSheet), findsOneWidget);
      expect(find.text('إضافة الصنف'), findsOneWidget);
      expect(sheetText('المستخدمة في المسموح: خضار، نشويات'), findsOneWidget);
      await capture(tester, 'after-food-lists-sheet-new-$name');

      await tester.tap(find.text('إضافة الصنف'));
      await settle(tester);
      expect(find.text('هذا الحقل مطلوب.'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      await capture(tester, 'after-food-lists-sheet-validation-$name');

      await tester.enterText(sheetField(0), 'زيت زيتون');
      await tester.enterText(sheetField(1), 'دهون صحية');
      await settle(tester);
      await tester.tap(find.text('إضافة الصنف'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(EditorSheet), findsNothing);
      expect(find.text('دهون صحية'), findsOneWidget);
      expect(find.text('زيت زيتون'), findsOneWidget);
      expect(find.text('مسموح (4)'), findsOneWidget);
      expect(find.text('أُضيف زيت زيتون إلى المسموح.'), findsOneWidget);
    });
  }

  testWidgets('edit a food from its row: category, then list', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.tap(find.text('شوفان'));
    await settle(tester);
    expect(find.text('تعديل الصنف'), findsOneWidget);
    expect(find.text('حفظ الصنف'), findsOneWidget);
    await capture(tester, 'after-food-lists-sheet-edit');

    await tester.enterText(sheetField(1), 'حبوب');
    await tester.tap(find.text('حفظ الصنف'));
    await settle(tester);
    expect(find.byType(EditorSheet), findsNothing);
    expect(find.text('حبوب'), findsOneWidget);
    expect(find.text('حُفظ شوفان.'), findsOneWidget);

    // Moving a food to the other list shows that list.
    await tester.tap(find.text('خبز أسمر'));
    await settle(tester);
    await tester.tap(sheetText('ممنوع'));
    await settle(tester);
    expect(sheetText('المستخدمة في الممنوع: سكريات، مقليات'), findsOneWidget);
    await tester.tap(find.text('حفظ الصنف'));
    await settle(tester);
    expect(find.text('مسموح (2)'), findsOneWidget);
    expect(find.text('ممنوع (3)'), findsOneWidget);
    expect(find.text('خبز أسمر'), findsOneWidget);
    expect(find.text('المشروبات الغازية'), findsOneWidget);
  });

  testWidgets('closing with unsaved changes asks first', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.tap(find.text('صنف جديد'));
    await settle(tester);
    await tester.tap(sheetText('ممنوع'));
    await settle(tester);
    await tester.tap(find.byTooltip('إغلاق'));
    await settle(tester);
    expect(find.text('تجاهل التغييرات؟'), findsOneWidget);
  });
}
