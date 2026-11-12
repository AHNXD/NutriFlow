import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/screens/calculator/calculator_screen.dart';
import 'package:nutri_flow/theme/app_theme.dart';
import 'package:nutri_flow/ui/fields.dart';

/// The working has to be *hidden by default and reachable on demand* — a
/// dietitian should be able to check a number without the screen drowning
/// in arithmetic the rest of the time. These tests hold that contract.
void main() {
  setUpAll(() async {
    final file = File('assets/fonts/Cairo-Variable.ttf');
    final loader = FontLoader('Cairo')
      ..addFont(Future.value(file.readAsBytesSync().buffer.asByteData()));
    await loader.load();
  });

  Widget harness() => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: const CalculatorScreen(),
  );

  /// Fills age/height/weight so the results column renders at all.
  Future<void> enterBody(WidgetTester tester) async {
    await tester.enterText(find.widgetWithText(NumberField, 'العمر'), '35');
    await tester.enterText(find.widgetWithText(NumberField, 'الطول'), '175');
    await tester.enterText(find.widgetWithText(NumberField, 'الوزن'), '80');
    await tester.pumpAndSettle();
  }

  setUp(() => TestWidgetsFlutterBinding.ensureInitialized());

  testWidgets('steps stay hidden until the reveal is tapped', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(harness());
    await enterBody(tester);

    // Collapsed: the invitation is there, the arithmetic is not.
    expect(find.text('كيف تم الحساب؟'), findsWidgets);
    // Mifflin's sex term only appears inside the expanded working.
    expect(find.textContaining('6.25×175'), findsNothing);

    await tester.tap(find.text('كيف تم الحساب؟').first);
    await tester.pumpAndSettle();

    expect(find.textContaining('6.25×175'), findsOneWidget);
    expect(find.text('إخفاء التفاصيل'), findsWidgets);
  });

  testWidgets('one action opens and closes every panel', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(harness());
    await enterBody(tester);

    expect(find.text('إخفاء التفاصيل'), findsNothing);

    // The app-bar toggle, so a whole calculation can be checked at once.
    await tester.tap(find.byTooltip('إظهار تفاصيل كل الحسابات'));
    await tester.pumpAndSettle();

    // Energy, macros and exchanges all opened.
    expect(find.text('إخفاء التفاصيل'), findsNWidgets(3));
    // A step from each: BMR, the macro split, and the exchange solve.
    expect(find.textContaining('6.25×175'), findsOneWidget);
    // '÷ 4' is the carbohydrate macro step; '÷ 7' is the meat exchange
    // divide, so each panel is identified by arithmetic only it contains.
    expect(find.textContaining('÷ 4'), findsWidgets);
    expect(find.textContaining('÷ 7'), findsWidgets);

    await tester.tap(find.byTooltip('إخفاء كل التفاصيل'));
    await tester.pumpAndSettle();
    expect(find.text('إخفاء التفاصيل'), findsNothing);
  });

  testWidgets('the portion unit is optional and labelled as such', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1440, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(harness());
    await enterBody(tester);

    // Default: follows the American convention, so no custom marker.
    expect(find.textContaining('اختياري'), findsOneWidget);
    expect(find.textContaining('وحدة مخصّصة'), findsNothing);
    expect(find.textContaining('×1 من حصة'), findsOneWidget);

    // Switching to a 30 g portion restates the starch exchange.
    await tester.tap(find.widgetWithText(ChoiceChip, '30 غ'));
    await tester.pumpAndSettle();

    expect(find.textContaining('وحدة مخصّصة'), findsOneWidget);
    expect(find.textContaining('×2 من حصة'), findsOneWidget);
    // 30 g carb carries 6 g protein and 2 g fat, not the list's 3 and 1.
    expect(find.textContaining('كارب 30 · بروتين 6 · دهون 2'), findsWidgets);
  });
}
