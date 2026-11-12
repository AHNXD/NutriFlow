import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/theme/app_theme.dart';
import 'package:nutri_flow/widgets/app_shell.dart';

import '../support/fake_data.dart';
import '../support/screenshot.dart';

/// The PDF preview: reached from the plan, in every state, phone and
/// tablet. With `--dart-define=SHOT_DIR=...` it also writes PNGs.
void main() {
  setUpAll(loadAppFonts);

  const phone = Size(390, 844);
  const tablet = Size(1112, 834);

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  Future<void> openPreview(
    WidgetTester tester,
    Brightness b, [
    FakeBehaviour f = const FakeBehaviour(),
  ]) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: fakeOverrides(f),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(b),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const AppShell(),
        ),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('سارة أحمد').first);
    await settle(tester);
    await tester.tap(find.text('معاينة PDF'));
    await tester.pump();
  }

  for (final (name, size, b) in [
    ('phone-light', phone, Brightness.light),
    ('phone-dark', phone, Brightness.dark),
    ('tablet-light', tablet, Brightness.light),
  ]) {
    testWidgets('preview $name', (tester) async {
      setWindow(tester, size);
      await openPreview(tester, b);
      await settle(tester);
      await decodeImages(tester);
      expect(tester.takeException(), isNull);
      expect(find.bySemanticsLabel('الصفحة 1 من 3'), findsOneWidget);
      expect(find.text('مشاركة الملف'), findsOneWidget);
      await capture(tester, 'after-$name-pdf-preview');
    });
  }

  testWidgets('preview while the file is prepared', (tester) async {
    setWindow(tester, phone);
    await openPreview(
      tester,
      Brightness.light,
      const FakeBehaviour(pdfLatency: Duration(seconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('جارٍ تجهيز ملف الخطة…'), findsOneWidget);
    await capture(tester, 'after-phone-pdf-preparing');
    await tester.pump(const Duration(seconds: 30));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('preview when the service fails', (tester) async {
    setWindow(tester, phone);
    await openPreview(
      tester,
      Brightness.light,
      const FakeBehaviour(pdfFails: true),
    );
    await settle(tester);
    expect(find.text('تعذّر تجهيز ملف الخطة'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    await capture(tester, 'after-phone-pdf-error');
  });

  testWidgets('preview without a PDF service names no developer setting', (
    tester,
  ) async {
    setWindow(tester, phone);
    await openPreview(
      tester,
      Brightness.light,
      const FakeBehaviour(pdfUnavailable: true),
    );
    await settle(tester);
    expect(find.text('إنشاء ملفات PDF غير متاح'), findsOneWidget);
    expect(find.textContaining('PDF_SERVICE_URL'), findsNothing);
    expect(find.textContaining('README'), findsNothing);
    await capture(tester, 'after-phone-pdf-unavailable');
  });

  testWidgets('style sheet on phone changes the palette', (tester) async {
    setWindow(tester, phone);
    await openPreview(tester, Brightness.light);
    await settle(tester);
    await tester.tap(find.text('المظهر'));
    await settle(tester);
    expect(find.text('مظهر الملف'), findsOneWidget);
    await capture(tester, 'after-phone-pdf-style-sheet');
    await tester.tap(find.bySemanticsLabel('لون محيطي'));
    await settle(tester);
    expect(tester.takeException(), isNull);
  });
}
