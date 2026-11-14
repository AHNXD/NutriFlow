import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/screens/settings/settings_screen.dart';

import 'support/fake_data.dart';
import 'support/harness.dart';

void main() {
  testWidgets('the legacy app can sign out too', (tester) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = FakeAuthService();
    await tester.pumpWidget(
      testApp(Brightness.light, home: const SettingsScreen(), auth: auth),
    );
    await settle(tester);
    expect(find.text(sampleDietitian.fullName), findsWidgets);
    await tester.ensureVisible(find.text('تسجيل الخروج'));
    await tester.tap(find.text('تسجيل الخروج'));
    await settle(tester);
    expect(auth.signOuts, 1);
  });
}
