import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/bootstrap.dart';
import 'package:nutri_flow/theme/appearance.dart';

void main() {
  test('an unreadable appearance store still starts the app', () async {
    // Before runApp: a throw here was a blank screen at every launch.
    final store = await openAppearanceStore(
      open: () => Future<AppearanceStore>.error(
        PlatformException(code: 'prefs-unavailable'),
      ),
    );
    expect(store, isNull);
  });
}
