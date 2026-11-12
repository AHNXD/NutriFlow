import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/screens/tips_bank/messages_screen.dart';
import 'package:nutri_flow/screens/tips_bank/tips_screen.dart';
import 'package:nutri_flow/ui/buttons.dart';
import 'package:nutri_flow/ui/form_surfaces.dart';

import '../support/fake_data.dart';
import '../support/harness.dart';
import '../support/screenshot.dart';

/// The two banks that used to share a tabbed screen, reached from the shell
/// the way a dietitian gets there: البنوك, then النصائح or الرسائل التحفيزية.
void main() {
  setUpAll(loadAppFonts);

  const sizes = [
    ('phone-light', phone, Brightness.light),
    ('phone-dark', phone, Brightness.dark),
    ('small-phone-light', smallPhone, Brightness.light),
    ('tablet-light', tablet, Brightness.light),
  ];

  Future<void> openBank(
    WidgetTester tester,
    String bank,
    Size size,
    Brightness b, [
    FakeBehaviour f = const FakeBehaviour(),
  ]) async {
    setWindow(tester, size);
    await tester.pumpWidget(testApp(b, fakes: f));
    await settle(tester);
    await goTo(tester, 'البنوك');
    await tester.ensureVisible(find.text(bank).first);
    await settle(tester);
    await tester.tap(find.text(bank).first);
    await settle(tester);
  }

  group('tips', () {
    Future<void> openTips(
      WidgetTester tester,
      Size size,
      Brightness b, [
      FakeBehaviour f = const FakeBehaviour(),
    ]) async {
      await openBank(tester, 'النصائح', size, b, f);
      expect(find.byType(TipsScreen), findsOneWidget);
    }

    Finder sheetField() => find.descendant(
      of: find.byType(EditorSheet),
      matching: find.byType(TextField),
    );

    for (final (name, size, b) in sizes) {
      testWidgets('tips bank $name', (tester) async {
        await openTips(tester, size, b);
        expect(tester.takeException(), isNull);
        expect(
          find.text('نوم سبع ساعات يساعد على ضبط الشهية.'),
          findsOneWidget,
        );
        expect(find.text('الجوع'), findsOneWidget);
        expect(find.text('نصيحة جديدة'), findsOneWidget);
        await capture(tester, 'after-tips-$name');
      });
    }

    testWidgets('banks index lists seven banks', (tester) async {
      setWindow(tester, phone);
      await tester.pumpWidget(testApp(Brightness.light));
      await settle(tester);
      await goTo(tester, 'البنوك');
      for (final title in [
        'الوصفات',
        'بنك الحصص',
        'المشروبات المساعدة',
        'المكملات الغذائية',
        'المسموح والممنوع',
        'النصائح',
        'الرسائل التحفيزية',
      ]) {
        expect(find.text(title), findsOneWidget);
      }
      expect(find.text('رسالة الختام في آخر الخطة'), findsOneWidget);
      expect(find.text('عنوان كل يوم في الخطة'), findsOneWidget);
      await capture(tester, 'after-tips-banks-index');
    });

    testWidgets('search by text or category, no results, clear', (
      tester,
    ) async {
      await openTips(tester, phone, Brightness.light);
      await tester.enterText(find.byType(TextField), 'ترطيب');
      await settle(tester);
      expect(find.text('وزّعي شرب الماء على اليوم كله.'), findsOneWidget);
      expect(find.text('نوم سبع ساعات يساعد على ضبط الشهية.'), findsNothing);
      await tester.enterText(find.byType(TextField), 'رياضة');
      await settle(tester);
      expect(find.text('لا نتائج لـ «رياضة»'), findsOneWidget);
      await capture(tester, 'after-tips-no-results');
      await tester.tap(find.text('مسح البحث').last);
      await settle(tester);
      expect(find.text('نوم سبع ساعات يساعد على ضبط الشهية.'), findsOneWidget);
    });

    testWidgets('tips bank error', (tester) async {
      await openTips(
        tester,
        phone,
        Brightness.light,
        const FakeBehaviour(fail: true),
      );
      expect(find.text('تعذّر تحميل البيانات'), findsOneWidget);
      expect(find.text('إعادة المحاولة'), findsOneWidget);
      await capture(tester, 'after-tips-error');
    });

    testWidgets('tips bank empty', (tester) async {
      await openTips(
        tester,
        phone,
        Brightness.light,
        const FakeBehaviour(noTips: true),
      );
      expect(find.text('لا نصائح بعد'), findsOneWidget);
      expect(find.text('إضافة أول نصيحة'), findsOneWidget);
      await capture(tester, 'after-tips-empty');
    });

    testWidgets('delete from the row menu confirms by name', (tester) async {
      await openTips(tester, phone, Brightness.light);
      await tester.tap(
        find.byTooltip('خيارات نصيحة وزّعي شرب الماء على اليوم كله'),
      );
      await settle(tester);
      await tester.tap(find.text('حذف النصيحة'));
      await settle(tester);
      expect(
        find.text('حذف نصيحة «وزّعي شرب الماء على اليوم كله»؟'),
        findsOneWidget,
      );
      await capture(tester, 'after-tips-delete-confirm');
      await tester.tap(find.text('حذف النصيحة').last);
      await settle(tester);
      expect(find.text('وزّعي شرب الماء على اليوم كله.'), findsNothing);
      expect(find.text('حُذفت النصيحة.'), findsOneWidget);
    });

    for (final (name, size, b) in sizes) {
      testWidgets('new tip sheet $name: validation, then add', (tester) async {
        await openTips(tester, size, b);
        await tester.tap(find.text('نصيحة جديدة'));
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.byType(EditorSheet), findsOneWidget);
        await capture(tester, 'after-tips-sheet-new-$name');

        await tester.tap(find.text('إضافة النصيحة'));
        await settle(tester);
        expect(find.text('هذا الحقل مطلوب.'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await capture(tester, 'after-tips-sheet-validation-$name');

        await tester.enterText(sheetField(), 'المشي بعد العشاء يحسّن الهضم.');
        await tester.tap(find.text('تحفيز').last);
        await settle(tester);
        await tester.tap(find.text('إضافة النصيحة'));
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.byType(EditorSheet), findsNothing);
        expect(find.text('المشي بعد العشاء يحسّن الهضم.'), findsOneWidget);
        expect(find.text('تحفيز'), findsOneWidget);
        expect(find.text('أُضيفت النصيحة.'), findsOneWidget);
      });
    }

    testWidgets('edit a tip from its row', (tester) async {
      await openTips(tester, phone, Brightness.light);
      await tester.tap(find.text('نوم سبع ساعات يساعد على ضبط الشهية.'));
      await settle(tester);
      expect(find.text('تعديل النصيحة'), findsOneWidget);
      expect(find.text('حفظ النصيحة'), findsOneWidget);
      await capture(tester, 'after-tips-sheet-edit');

      await tester.tap(find.text('عام').last);
      await tester.tap(find.text('حفظ النصيحة'));
      await settle(tester);
      expect(find.byType(EditorSheet), findsNothing);
      expect(find.text('عام'), findsOneWidget);
      expect(find.text('الجوع'), findsNothing);
      expect(find.text('حُفظت النصيحة.'), findsOneWidget);
    });

    testWidgets('closing with unsaved changes asks first', (tester) async {
      await openTips(tester, phone, Brightness.light);
      await tester.tap(find.text('نصيحة جديدة'));
      await settle(tester);
      await tester.tap(find.text('الترطيب').last);
      await settle(tester);
      await tester.tap(find.byTooltip('إغلاق'));
      await settle(tester);
      expect(find.text('تجاهل التغييرات؟'), findsOneWidget);
    });
  });

  group('motivational messages', () {
    Future<void> openMessages(
      WidgetTester tester,
      Size size,
      Brightness b, [
      FakeBehaviour f = const FakeBehaviour(),
    ]) async {
      await openBank(tester, 'الرسائل التحفيزية', size, b, f);
      expect(find.byType(MessagesScreen), findsOneWidget);
    }

    Finder rowField() => find.descendant(
      of: find.byType(MessagesScreen),
      matching: find.byType(TextField),
    );

    const third = 'الاستمرار أهم من الكمال.';

    Finder rowAction(String tooltip) => find.byWidgetPredicate(
      (w) => w is AppIconButton && w.tooltip == tooltip,
    );

    for (final (name, size, b) in sizes) {
      testWidgets('messages bank $name, edit in place', (tester) async {
        await openMessages(tester, size, b);
        expect(tester.takeException(), isNull);
        expect(find.text(third), findsOneWidget);
        expect(find.text('رسالة جديدة'), findsOneWidget);
        await capture(tester, 'after-messages-$name');

        // Tapping a row turns it into a field at the same height: the rows
        // below do not move.
        final rowBefore = tester.getRect(find.byKey(const ValueKey('m2')));
        final belowBefore = tester.getRect(find.byKey(const ValueKey('m3')));
        await tester.tap(find.text('اشرب كوب ماء قبل كل وجبة.'));
        await settle(tester);
        expect(tester.takeException(), isNull);
        final rowAfter = tester.getRect(find.byKey(const ValueKey('edit-m2')));
        expect(rowAfter, rowBefore);
        expect(tester.getRect(find.byKey(const ValueKey('m3'))), belowBefore);
        expect(rowAction('حفظ الرسالة'), findsOneWidget);
        await capture(tester, 'after-messages-edit-$name');
      });
    }

    testWidgets('Enter saves the edited row', (tester) async {
      await openMessages(tester, phone, Brightness.light);
      await tester.tap(find.text(third));
      await settle(tester);
      // Search fields come first; the row's field is the last.
      await tester.enterText(rowField().last, 'الاستمرار أهم من السرعة.');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(find.byKey(const ValueKey('edit-m3')), findsNothing);
      expect(find.text('الاستمرار أهم من السرعة.'), findsOneWidget);
      expect(find.text(third), findsNothing);
      expect(find.text('حُفظت الرسالة.'), findsOneWidget);
    });

    testWidgets('the keyboard done action saves too', (tester) async {
      await openMessages(tester, phone, Brightness.light);
      await tester.tap(find.text(third));
      await settle(tester);
      await tester.enterText(rowField().last, 'خطوة اليوم تكفي.');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(find.text('خطوة اليوم تكفي.'), findsOneWidget);
      expect(find.byKey(const ValueKey('edit-m3')), findsNothing);
    });

    testWidgets('Escape cancels without saving', (tester) async {
      await openMessages(tester, phone, Brightness.light);
      await tester.tap(find.text(third));
      await settle(tester);
      await tester.enterText(rowField().last, 'نص لن يُحفظ');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.byKey(const ValueKey('edit-m3')), findsNothing);
      expect(find.text(third), findsOneWidget);
      expect(find.text('نص لن يُحفظ'), findsNothing);
    });

    for (final (name, size, b) in sizes) {
      testWidgets('new message row $name: empty, then add', (tester) async {
        await openMessages(tester, size, b);
        await tester.tap(find.text('رسالة جديدة'));
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('new-message')), findsOneWidget);
        await capture(tester, 'after-messages-new-$name');

        await tester.tap(rowAction('حفظ الرسالة'));
        await settle(tester);
        expect(find.text('اكتب نص الرسالة قبل الحفظ.'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await capture(tester, 'after-messages-new-validation-$name');

        await tester.enterText(rowField().last, 'ابدأ يومك بكوب ماء.');
        await tester.tap(rowAction('حفظ الرسالة'));
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('new-message')), findsNothing);
        expect(find.text('ابدأ يومك بكوب ماء.'), findsOneWidget);
        expect(find.text('أُضيفت الرسالة.'), findsOneWidget);
      });
    }

    testWidgets('search, no results, clear', (tester) async {
      await openMessages(tester, phone, Brightness.light);
      await tester.enterText(find.byType(TextField), 'ماء');
      await settle(tester);
      expect(find.text('اشرب كوب ماء قبل كل وجبة.'), findsOneWidget);
      expect(find.text(third), findsNothing);
      await tester.enterText(find.byType(TextField), 'رياضة');
      await settle(tester);
      expect(find.text('لا نتائج لـ «رياضة»'), findsOneWidget);
      await capture(tester, 'after-messages-no-results');
      await tester.tap(find.text('مسح البحث').last);
      await settle(tester);
      expect(find.text(third), findsOneWidget);
    });

    testWidgets('messages bank error', (tester) async {
      await openMessages(
        tester,
        phone,
        Brightness.light,
        const FakeBehaviour(fail: true),
      );
      expect(find.text('تعذّر تحميل البيانات'), findsOneWidget);
      await capture(tester, 'after-messages-error');
    });

    testWidgets('messages bank empty, then the first message', (tester) async {
      await openMessages(
        tester,
        phone,
        Brightness.light,
        const FakeBehaviour(noMessages: true),
      );
      expect(find.text('لا رسائل تحفيزية بعد'), findsOneWidget);
      await capture(tester, 'after-messages-empty');
      await tester.tap(find.text('إضافة أول رسالة'));
      await settle(tester);
      expect(find.byKey(const ValueKey('new-message')), findsOneWidget);
      await tester.tap(rowAction('إلغاء'));
      await settle(tester);
      expect(find.text('لا رسائل تحفيزية بعد'), findsOneWidget);
    });

    testWidgets('delete from the row menu confirms by name', (tester) async {
      await openMessages(tester, phone, Brightness.light);
      await tester.tap(find.byTooltip('خيارات رسالة الاستمرار أهم من الكمال'));
      await settle(tester);
      await capture(tester, 'after-messages-row-menu');
      await tester.tap(find.text('حذف الرسالة'));
      await settle(tester);
      expect(find.text('حذف رسالة «الاستمرار أهم من الكمال»؟'), findsOneWidget);
      await capture(tester, 'after-messages-delete-confirm');
      await tester.tap(find.text('حذف الرسالة').last);
      await settle(tester);
      expect(find.text(third), findsNothing);
      expect(find.text('حُذفت الرسالة.'), findsOneWidget);
    });
  });
}
