import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/screens/recipe_bank/recipe_bank_screen.dart';

import '../support/fake_data.dart';
import '../support/harness.dart';
import '../support/screenshot.dart';

/// The recipe bank and its add/edit form, reached from the shell the way a
/// dietitian gets there: البنوك, then الوصفات.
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
    // On a tablet the banks open beside their list, recipes first.
    if (find.byType(RecipeBankScreen).evaluate().isEmpty) {
      await tester.tap(find.text('الوصفات'));
      await settle(tester);
    }
    expect(find.byType(RecipeBankScreen), findsOneWidget);
  }

  Finder chip(String label) => find.widgetWithText(ChoiceChip, label);

  for (final (name, size, b) in [
    ('phone-light', phone, Brightness.light),
    ('phone-dark', phone, Brightness.dark),
    ('small-phone-light', smallPhone, Brightness.light),
    ('tablet-light', tablet, Brightness.light),
  ]) {
    testWidgets('recipe bank $name', (tester) async {
      await openBank(tester, size, b);
      expect(tester.takeException(), isNull);
      expect(find.text('بيض مسلوق مع خبز أسمر'), findsOneWidget);
      expect(find.text('فطور · 3 مكوّنات'), findsOneWidget);
      expect(find.text('وصفة جديدة'), findsOneWidget);
      await capture(tester, 'after-recipes-$name');
    });
  }

  testWidgets('search by name, no results, clear', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.enterText(find.byType(TextField), 'شوربة');
    await settle(tester);
    expect(find.text('شوربة عدس'), findsOneWidget);
    expect(find.text('سلطة تبولة'), findsNothing);
    await tester.enterText(find.byType(TextField), 'كبسة');
    await settle(tester);
    expect(find.text('لا نتائج لـ «كبسة»'), findsOneWidget);
    await capture(tester, 'after-recipes-no-results');
    await tester.tap(find.text('مسح البحث').last);
    await settle(tester);
    expect(find.text('سلطة تبولة'), findsOneWidget);
  });

  testWidgets('meal-type filter, including a type with no recipes', (
    tester,
  ) async {
    await openBank(tester, phone, Brightness.light);
    await tester.tap(chip('سلطة'));
    await settle(tester);
    expect(find.text('سلطة تبولة'), findsOneWidget);
    expect(find.text('شوربة عدس'), findsNothing);
    await capture(tester, 'after-recipes-filter-salad');

    await tester.ensureVisible(chip('مشروب'));
    await settle(tester);
    await tester.tap(chip('مشروب'));
    await settle(tester);
    expect(find.text('لا وصفات من نوع «مشروب»'), findsOneWidget);
    await capture(tester, 'after-recipes-filter-empty-type');
    await tester.tap(find.text('عرض كل الوصفات'));
    await settle(tester);
    expect(find.text('شوربة عدس'), findsOneWidget);
  });

  testWidgets('recipe bank error', (tester) async {
    await openBank(
      tester,
      phone,
      Brightness.light,
      const FakeBehaviour(fail: true),
    );
    expect(find.text('تعذّر تحميل البيانات'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    await capture(tester, 'after-recipes-error');
  });

  testWidgets('recipe bank empty', (tester) async {
    await openBank(
      tester,
      phone,
      Brightness.light,
      const FakeBehaviour(noRecipes: true),
    );
    expect(find.text('لا وصفات بعد'), findsOneWidget);
    expect(find.text('إضافة أول وصفة'), findsOneWidget);
    await capture(tester, 'after-recipes-empty');
  });

  testWidgets('delete from the row menu confirms by name', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.tap(find.byTooltip('خيارات وصفة شوربة عدس'));
    await settle(tester);
    await capture(tester, 'after-recipes-row-menu');
    await tester.tap(find.text('حذف الوصفة'));
    await settle(tester);
    expect(find.text('حذف وصفة «شوربة عدس»؟'), findsOneWidget);
    await capture(tester, 'after-recipes-delete-confirm');
    await tester.tap(find.text('حذف الوصفة').last);
    await settle(tester);
    expect(find.text('شوربة عدس'), findsNothing);
    expect(find.text('حُذفت وصفة شوربة عدس.'), findsOneWidget);
  });

  for (final (name, size, b) in [
    ('phone-light', phone, Brightness.light),
    ('phone-dark', phone, Brightness.dark),
    ('small-phone-light', smallPhone, Brightness.light),
    ('tablet-light', tablet, Brightness.light),
  ]) {
    testWidgets('new recipe form $name: validation, then add', (tester) async {
      await openBank(tester, size, b);
      await tester.tap(find.text('وصفة جديدة'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('إضافة الوصفة'), findsOneWidget);
      await capture(tester, 'after-recipes-form-new-$name');

      await tester.tap(find.text('إضافة الوصفة'));
      await settle(tester);
      expect(find.text('هذا الحقل مطلوب.'), findsOneWidget);
      await capture(tester, 'after-recipes-form-validation-$name');

      await tester.enterText(find.byType(TextField).first, 'كبسة دجاج');
      await tester.tap(chip('غداء'));
      await settle(tester);
      await tester.tap(find.text('إضافة الوصفة'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(RecipeBankScreen), findsOneWidget);
      expect(find.text('كبسة دجاج'), findsOneWidget);
    });
  }

  testWidgets('edit a recipe from its row', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.tap(find.text('بيض مسلوق مع خبز أسمر'));
    await settle(tester);
    expect(find.text('تعديل الوصفة'), findsOneWidget);
    expect(find.text('حفظ الوصفة'), findsOneWidget);
    await capture(tester, 'after-recipes-form-edit');
    await tester.ensureVisible(find.textContaining('افصل بين الوسوم'));
    await settle(tester);
    await capture(tester, 'after-recipes-form-edit-bottom');

    await tester.enterText(find.byType(TextField).first, 'بيض مسلوق بالخبز');
    await tester.tap(find.text('حفظ الوصفة'));
    await settle(tester);
    expect(find.text('بيض مسلوق بالخبز'), findsOneWidget);
    expect(find.text('بيض مسلوق مع خبز أسمر'), findsNothing);
  });

  testWidgets('leaving with unsaved changes asks first', (tester) async {
    await openBank(tester, phone, Brightness.light);
    await tester.tap(find.text('وصفة جديدة'));
    await settle(tester);
    await tester.tap(chip('عشاء'));
    await settle(tester);
    await tester.tap(find.text('إلغاء'));
    await settle(tester);
    expect(find.text('تجاهل التغييرات؟'), findsOneWidget);
  });
}
