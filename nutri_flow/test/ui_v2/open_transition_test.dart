import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/ui_v2/shell/ink_shell.dart';

import 'support/ink_harness.dart';

/// Opening a list item grows it into its page (container transform). Every
/// frame of the open and the close must build without an error — an error
/// there shows as a red frame mid-animation.
void main() {
  setUpAll(loadInkFonts);

  for (final (tab, item, page) in [
    (InkTab.patients, 'سارة أحمد', 'الاحتياجات'),
    (InkTab.plans, 'سارة أحمد', 'فطور'),
  ]) {
    testWidgets('open and close from ${tab.name}, frame by frame', (tester) async {
      setWindow(tester, phone);
      setLook(tester);
      final errors = <String>{};
      final old = FlutterError.onError;
      FlutterError.onError = (d) {
        final m = d.exceptionAsString().split('\n').first;
        errors.add(m);
      };
      addTearDown(() => FlutterError.onError = old);

      await tester.pumpWidget(inkApp(home: InkShell(initial: tab)));
      await settleInk(tester);
      await tester.tap(find.text(item).first);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(find.textContaining(page), findsWidgets);
      await tester.tap(find.byTooltip('رجوع').last);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(errors, isEmpty);
    });
  }
}
