import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/providers/dietitian_profile_providers.dart';
import 'package:nutri_flow/screens/settings/settings_screen.dart';

import '../support/fake_data.dart';
import '../support/harness.dart';
import '../support/screenshot.dart';

/// Settings: the dietitian's profile (clinic logo and name for the PDF
/// cover), edited in place with its save action under the section.
void main() {
  setUpAll(loadAppFonts);

  const picker = MethodChannel('plugins.flutter.io/image_picker');

  Future<void> openSettings(
    WidgetTester tester,
    Brightness b, {
    FakeBehaviour fakes = const FakeBehaviour(),
  }) async {
    await tester.pumpWidget(testApp(b, fakes: fakes));
    await settle(tester);
    await goTo(tester, 'الإعدادات');
  }

  FakeProfileService profileService(WidgetTester tester) =>
      ProviderScope.containerOf(
            tester.element(find.byType(SettingsScreen)),
          ).read(dietitianProfileServiceProvider)
          as FakeProfileService;

  /// The gallery answers with the app's own logo.
  void mockGallery(WidgetTester tester) {
    final logo = File('assets/images/logo.png').absolute.path;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      picker,
      (call) async => logo,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        picker,
        null,
      ),
    );
  }

  /// Picking reads the file from disk, which runs on the real clock: let
  /// real time pass between frames until the picked logo is on screen.
  Future<void> waitForPick(WidgetTester tester) async {
    for (
      var i = 0;
      i < 20 && find.text('تغيير الشعار').evaluate().isEmpty;
      i++
    ) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    }
    await settle(tester);
  }

  Future<void> pickLogo(WidgetTester tester) async {
    await tester.tap(find.text('اختيار شعار'));
    await waitForPick(tester);
  }

  for (final (name, size, b) in [
    ('phone-light', phone, Brightness.light),
    ('phone-dark', phone, Brightness.dark),
    ('small-phone-light', smallPhone, Brightness.light),
    ('tablet-light', tablet, Brightness.light),
    ('tablet-dark', tablet, Brightness.dark),
  ]) {
    testWidgets('settings $name', (tester) async {
      setWindow(tester, size);
      await openSettings(tester, b);
      expect(tester.takeException(), isNull);
      expect(
        find.text('الإعدادات'),
        findsWidgets,
        reason: 'the page title matches the destination label',
      );
      expect(find.text('الملف الشخصي'), findsOneWidget);
      expect(find.text('د. لينا مراد'), findsOneWidget);
      expect(find.text('اختيار شعار'), findsOneWidget);
      await capture(tester, 'after-$name-settings');
    });
  }

  testWidgets('first use: no profile saved yet', (tester) async {
    setWindow(tester, phone);
    await openSettings(
      tester,
      Brightness.light,
      fakes: const FakeBehaviour(noProfile: true),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('مثال: د. لينا مراد — عيادة التغذية'), findsOneWidget);
    await capture(tester, 'after-phone-settings-empty');
  });

  testWidgets('loading shows a skeleton shaped like the section', (
    tester,
  ) async {
    setWindow(tester, phone);
    await tester.pumpWidget(
      testApp(
        Brightness.light,
        fakes: const FakeBehaviour(latency: Duration(seconds: 5)),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('الإعدادات').last);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('الملف الشخصي'), findsOneWidget);
    expect(find.text('حفظ التغييرات'), findsNothing);
    await capture(tester, 'after-phone-settings-loading');
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    expect(find.text('د. لينا مراد'), findsOneWidget);
  });

  testWidgets('load error offers a retry', (tester) async {
    setWindow(tester, phone);
    await openSettings(
      tester,
      Brightness.light,
      fakes: const FakeBehaviour(fail: true),
    );
    expect(find.text('تعذّر تحميل البيانات'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    expect(find.textContaining('SocketException'), findsNothing);
    await capture(tester, 'after-phone-settings-error');
  });

  testWidgets('pick a logo, rename, save; then remove the logo', (
    tester,
  ) async {
    setWindow(tester, phone);
    mockGallery(tester);
    await openSettings(tester, Brightness.light);

    await pickLogo(tester);
    expect(find.text('تغيير الشعار'), findsOneWidget);
    expect(find.text('إزالة الشعار'), findsOneWidget);
    await decodeImages(tester);
    await capture(tester, 'after-phone-settings-logo-picked');

    await tester.enterText(find.byType(TextField), 'عيادة لينا للتغذية');
    await tester.tap(find.text('حفظ التغييرات'));
    await settle(tester);
    expect(find.text('حُفظ الملف الشخصي.'), findsOneWidget);
    await capture(tester, 'after-phone-settings-saved');

    final service = profileService(tester);
    expect(service.uploads, hasLength(1));
    expect(service.saved.last.name, 'عيادة لينا للتغذية');
    expect(
      service.saved.last.logoUrl,
      'https://example.test/dietitian-logo/logo.png',
    );

    await tester.tap(find.text('إزالة الشعار'));
    await settle(tester);
    expect(find.text('اختيار شعار'), findsOneWidget);
    await tester.tap(find.text('حفظ التغييرات'));
    await settle(tester);
    expect(service.saved.last.logoUrl, isNull);
    expect(service.uploads, hasLength(1), reason: 'nothing new to upload');
  });

  testWidgets('the logo tile itself opens the gallery', (tester) async {
    setWindow(tester, smallPhone);
    mockGallery(tester);
    await openSettings(tester, Brightness.light);
    await tester.tap(find.byIcon(Icons.add_photo_alternate_outlined));
    await waitForPick(tester);
    expect(find.text('تغيير الشعار'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await decodeImages(tester);
    await capture(tester, 'after-small-phone-settings-logo-picked');
  });
}
