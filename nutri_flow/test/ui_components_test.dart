import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/theme/app_theme.dart';
import 'package:nutri_flow/ui/buttons.dart';
import 'package:nutri_flow/ui/dialogs.dart';
import 'package:nutri_flow/ui/fields.dart';
import 'package:nutri_flow/ui/form_surfaces.dart';
import 'package:nutri_flow/ui/number_input.dart';
import 'package:nutri_flow/ui/ui_strings.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildAppTheme(Brightness.light),
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar')],
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: child,
);

void main() {
  group('NumberInput', () {
    test('normalises Arabic-Indic, Eastern Arabic-Indic and separators', () {
      expect(NumberInput.normalize('٧٢٫٥'), '72.5');
      expect(NumberInput.normalize('۱۶۵'), '165');
      expect(NumberInput.normalize('72,5'), '72.5');
      expect(NumberInput.normalize('١٬٢٠٠'), '1200');
      expect(NumberInput.normalize('\u2066٨٠\u2069'), '80');
      expect(NumberInput.normalize('‏١٥‎'), '15');
    });

    test('parses any numeral system, rejects junk and empty', () {
      expect(NumberInput.parse('٧٢٫٥'), 72.5);
      expect(NumberInput.parse(' 1650 '), 1650);
      expect(NumberInput.parse(''), isNull);
      expect(NumberInput.parse('abc'), isNull);
    });

    test('formats without trailing zeros', () {
      expect(NumberInput.format(72.0), '72');
      expect(NumberInput.format(72.50), '72.5');
      expect(NumberInput.format(1.25, decimals: 2), '1.25');
    });
  });

  group('NumberTextInputFormatter', () {
    TextEditingValue run(NumberTextInputFormatter f, String text) =>
        f.formatEditUpdate(
          TextEditingValue.empty,
          TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
          ),
        );

    test('converts as typed and keeps one decimal point', () {
      final f = NumberTextInputFormatter(decimals: 1);
      expect(run(f, '٧٢٫٥').text, '72.5');
      expect(run(f, '72.55').text, '72.5');
      expect(run(f, '7.2.5').text, '7.25'.substring(0, 3));
      expect(run(f, '12kg').text, '12');
    });

    test('whole numbers drop the decimal point', () {
      final f = NumberTextInputFormatter(decimals: 0);
      expect(run(f, '7.5').text, '75');
    });

    test('cursor stays after the last kept character', () {
      final f = NumberTextInputFormatter(decimals: 1);
      final out = run(f, 'a١b٢');
      expect(out.text, '12');
      expect(out.selection.baseOffset, 2);
    });
  });

  group('NumberRule', () {
    String? check(NumberRule r, String v) => r.validate(
      v,
      requiredMessage: () => 'req',
      notANumber: () => 'nan',
      between: (a, b) => 'between $a $b',
      atLeast: (a) => 'min $a',
      atMost: (a) => 'max $a',
    );

    test('range messages name the bounds', () {
      const r = NumberRule(min: 2, max: 120);
      expect(check(r, '1'), 'between 2 120');
      expect(check(r, '٣٠'), isNull);
      expect(check(const NumberRule(min: 1), '0'), 'min 1');
      expect(check(const NumberRule(max: 31), '40'), 'max 31');
    });

    test('empty is fine unless required', () {
      expect(check(const NumberRule(), ''), isNull);
      expect(check(const NumberRule(required: true), ''), 'req');
    });
  });

  group('AppTextField validation timing', () {
    testWidgets(
      'no error while typing; error on blur; clears on next keystroke',
      (tester) async {
        final a = TextEditingController();
        final b = TextEditingController();
        addTearDown(a.dispose);
        addTearDown(b.dispose);
        await tester.pumpWidget(
          _app(
            Scaffold(
              body: Column(
                children: [
                  NumberField(
                    label: 'العمر',
                    controller: a,
                    min: 2,
                    max: 120,
                    decimals: 0,
                  ),
                  AppTextField(label: 'ملاحظات', controller: b),
                ],
              ),
            ),
          ),
        );

        await tester.tap(find.byType(TextField).first);
        await tester.enterText(find.byType(TextField).first, '1');
        await tester.pump();
        expect(find.text(UiStrings.numberBetween('2', '120')), findsNothing);

        // Leave the field.
        await tester.tap(find.byType(TextField).last);
        await tester.pump();
        expect(find.text(UiStrings.numberBetween('2', '120')), findsOneWidget);

        // Back in, first corrective keystroke clears it.
        await tester.enterText(find.byType(TextField).first, '12');
        await tester.pump();
        expect(find.text(UiStrings.numberBetween('2', '120')), findsNothing);
      },
    );

    testWidgets('submit reveals every error and focuses the first', (
      tester,
    ) async {
      final name = TextEditingController();
      final days = TextEditingController(text: '0');
      addTearDown(name.dispose);
      addTearDown(days.dispose);
      var saved = false;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => FormPage(
              title: 'خطة جديدة',
              submitLabel: 'إنشاء الخطة',
              onSubmit: () async {
                saved = true;
                return true;
              },
              children: [
                AppTextField(
                  label: 'اسم المريض/ة',
                  controller: name,
                  required: true,
                ),
                NumberField(
                  label: 'عدد الأيام',
                  controller: days,
                  min: 1,
                  max: 31,
                  decimals: 0,
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('إنشاء الخطة'));
      await tester.pump();
      expect(
        saved,
        isFalse,
        reason: 'the submit button stays enabled but does not save',
      );
      expect(find.text(UiStrings.fieldRequired), findsOneWidget);
      expect(find.text(UiStrings.numberBetween('1', '31')), findsOneWidget);
      final first = tester.widget<TextField>(find.byType(TextField).first);
      expect(first.focusNode!.hasFocus, isTrue);
    });
  });

  testWidgets('destructive confirmation opens with Cancel focused', (
    tester,
  ) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) {
            ctx = context;
            return const Scaffold();
          },
        ),
      ),
    );
    final result = confirmDestructive(
      ctx,
      title: 'حذف خطة «سارة أحمد»؟',
      confirmLabel: 'حذف الخطة',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('حذف خطة «سارة أحمد»؟'), findsOneWidget);

    // Enter activates the focused button: it must be Cancel.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.text('حذف خطة «سارة أحمد»؟'),
      findsNothing,
      reason: 'Enter closed the dialog',
    );
    expect(await result, isFalse, reason: 'and it was Cancel, not Delete');
  });

  testWidgets('icon buttons are 48 px squares named by their tooltip', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Center(
            child: AppIconButton(
              icon: Icons.delete_outline,
              tooltip: 'حذف الوجبة',
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    final size = tester.getSize(find.byType(IconButton));
    expect(size.width, 48);
    expect(size.height, 48);
    expect(find.bySemanticsLabel('حذف الوجبة'), findsOneWidget);
    expect(find.byTooltip('حذف الوجبة'), findsOneWidget);
  });
}
