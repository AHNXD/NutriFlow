import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/theme/appearance.dart';
import 'package:nutri_flow/features/settings/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/app_harness.dart';

/// Light/dark choice: saved on the device, restored before the first frame
/// after a restart, and defaulting to System.
void main() {
  setUpAll(loadInkFonts);

  Future<void> launch(WidgetTester tester, AppearanceStore store) =>
      tester.pumpWidget(
        inkApp(
          home: const SettingsScreen(),
          overrides: [appearanceStoreProvider.overrideWithValue(store)],
        ),
      );

  ThemeMode modeOf(WidgetTester tester) =>
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;

  testWidgets('dark survives an app restart, with no flash on launch', (
    tester,
  ) async {
    setWindow(tester, phone);
    setLook(tester); // the device itself is in light mode
    SharedPreferences.setMockInitialValues({});

    // First launch: nothing saved, so System.
    await launch(tester, await AppearanceStore.open());
    await settleInk(tester);
    expect(modeOf(tester), ThemeMode.system);

    await tester.scrollUntilVisible(
      find.text('داكن'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('داكن'));
    await settleInk(tester);
    expect(modeOf(tester), ThemeMode.dark);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('appearance.mode.v1'), 'dark');

    // "Restart": tear the app down and launch it again from storage.
    await tester.pumpWidget(const SizedBox());
    await launch(tester, await AppearanceStore.open());
    // The very first frame is already dark: read before runApp.
    expect(modeOf(tester), ThemeMode.dark);
    expect(
      Theme.of(tester.element(find.byType(SettingsScreen))).brightness,
      Brightness.dark,
    );
  });

  testWidgets('a corrupt saved value falls back to System', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    SharedPreferences.setMockInitialValues({'appearance.mode.v1': 'neon'});
    await launch(tester, await AppearanceStore.open());
    expect(modeOf(tester), ThemeMode.system);
  });

  testWidgets('labels are localized (Arabic here; English is generated too)', (
    tester,
  ) async {
    setWindow(tester, phone);
    setLook(tester);
    SharedPreferences.setMockInitialValues({});
    await launch(tester, await AppearanceStore.open());
    await settleInk(tester);
    await tester.scrollUntilVisible(
      find.text('النظام'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    for (final label in ['المظهر', 'النظام', 'فاتح', 'داكن']) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    await capture(tester, 'appearance-settings');
  });
}
