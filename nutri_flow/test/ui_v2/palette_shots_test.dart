import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/ui_v2/appearance.dart';
import 'package:nutri_flow/ui_v2/screens/calculator/calculator_screen.dart';
import 'package:nutri_flow/ui_v2/screens/plan_builder/plan_builder_screen.dart';
import 'package:nutri_flow/ui_v2/screens/settings/settings_screen.dart';
import 'package:nutri_flow/ui_v2/shell/ink_shell.dart';
import 'package:nutri_flow/ui_v2/theme/ink_palettes.dart';

import 'support/ink_harness.dart';

/// Each palette, light and dark, on the screens that carry the most colour.
void main() {
  setUpAll(loadInkFonts);

  for (final palette in InkPalette.values) {
    for (final b in Brightness.values) {
      for (final (screen, home) in <(String, Widget)>[
        ('home', const InkShell()),
        ('builder', const PlanBuilderScreen(planId: samplePlanId)),
        ('calc', const CalculatorScreen()),
        ('settings', const SettingsScreen()),
      ]) {
        testWidgets('${palette.name} ${b.name} $screen', (tester) async {
          setWindow(tester, phone);
          setLook(tester, brightness: b);
          await tester.pumpWidget(inkApp(home: home));
          ProviderScope.containerOf(
            tester.element(find.byType(MaterialApp)),
          ).read(appearanceProvider.notifier).setPalette(palette);
          await settleInk(tester);
          if (screen == 'calc') {
            final fields = find.byType(TextField);
            await tester.enterText(fields.at(0), '34');
            await tester.enterText(fields.at(1), '165');
            await tester.enterText(fields.at(2), '72');
            FocusManager.instance.primaryFocus?.unfocus();
            await settleInk(tester);
          }
          expect(tester.takeException(), isNull);
          await capture(tester, '${palette.name}-${b.name}-$screen');
        });
      }
    }
  }
}
