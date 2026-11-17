import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/theme/appearance.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'a failed save keeps the new look and raises no unhandled error',
    () async {
      final container = ProviderContainer(
        overrides: [
          appearanceStoreProvider.overrideWithValue(
            AppearanceStore(_UnwritablePrefs()),
          ),
        ],
      );
      addTearDown(container.dispose);

      container.read(appearanceProvider.notifier).setMode(ThemeMode.dark);
      // Let the background write fail.
      await Future<void>.delayed(Duration.zero);
      expect(container.read(appearanceProvider).mode, ThemeMode.dark);
    },
  );

  test('a successful save is what the next launch reads', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await AppearanceStore.open();
    final container = ProviderContainer(
      overrides: [appearanceStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);

    container.read(appearanceProvider.notifier).setMode(ThemeMode.light);
    await Future<void>.delayed(Duration.zero);
    expect((await AppearanceStore.open()).read().mode, ThemeMode.light);
  });
}

/// Storage that reads as empty and refuses every write (a full disk, a
/// platform channel that is not there).
class _UnwritablePrefs extends Fake implements SharedPreferences {
  @override
  String? getString(String key) => null;

  @override
  Future<bool> setString(String key, String value) async =>
      throw PlatformException(code: 'write_failed');

  @override
  Future<bool> remove(String key) async =>
      throw PlatformException(code: 'write_failed');
}
