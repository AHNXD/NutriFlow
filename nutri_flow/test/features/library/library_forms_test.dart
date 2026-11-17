import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/features/library/library_forms.dart';

import '../../support/app_harness.dart';

void main() {
  setUpAll(loadInkFonts);

  testWidgets('a refused photo permission is said, not dropped', (
    tester,
  ) async {
    const channel = MethodChannel('plugins.flutter.io/image_picker');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => throw PlatformException(code: 'photo_access_denied'),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    setWindow(tester, phone);
    await tester.pumpWidget(inkApp(home: const Scaffold(body: SizedBox())));
    await settleInk(tester);

    unawaited(showRecipeForm(tester.element(find.byType(SizedBox).first)));
    await settleInk(tester);
    await tester.tap(find.text('إضافة صورة'));
    await settleInk(tester);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('تعذّر فتح الصورة.'), findsOneWidget);
    // The form stays open and usable.
    expect(find.text('إضافة الوصفة'), findsOneWidget);
  });
}
