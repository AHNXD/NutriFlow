import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/screens/home/setup_required_screen.dart';

import '../support/harness.dart';
import '../support/screenshot.dart';

/// The screen shown when the app was built without a database connection:
/// one card for the dietitian, with the installer's details folded away.
void main() {
  setUpAll(loadAppFonts);

  for (final (name, size, b) in [
    ('phone-light', phone, Brightness.light),
    ('phone-dark', phone, Brightness.dark),
    ('small-phone-light', smallPhone, Brightness.light),
    ('tablet-light', tablet, Brightness.light),
    ('tablet-dark', tablet, Brightness.dark),
  ]) {
    testWidgets('setup required $name', (tester) async {
      setWindow(tester, size);
      await tester.pumpWidget(testApp(b, home: const SetupRequiredScreen()));
      await settle(tester);
      expect(find.text(SetupRequiredScreen.body), findsOneWidget);
      expect(find.byType(SelectableText), findsNothing);
      await capture(tester, 'after-setup-required-$name');

      await tester.tap(find.text('تفاصيل للمطوّر'));
      await settle(tester);
      expect(find.byType(SelectableText), findsOneWidget);
      expect(tester.takeException(), isNull);
      await capture(tester, 'after-setup-required-$name-details');
    });
  }
}
