import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/services/secure_session_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The platform keychain: on iOS and macOS it outlives the app.
class _Keychain implements SecureStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

const _session = '{"access_token":"a","refresh_token":"r"}';

void main() {
  test('a session left in the keychain by an earlier install is dropped: '
      'reinstalling does not sign the previous user back in', () async {
    // Deleting the app wiped its preferences, not the keychain.
    SharedPreferences.setMockInitialValues({});
    final keychain = _Keychain()..values['nutriflow.session'] = _session;
    final storage = SecureSessionStorage(keychain);
    await storage.initialize();
    expect(await storage.hasAccessToken(), isFalse);
    expect(keychain.values, isEmpty);
  });

  test('the same install keeps its session from launch to launch', () async {
    SharedPreferences.setMockInitialValues({});
    final keychain = _Keychain();
    await SecureSessionStorage(keychain).initialize();
    await SecureSessionStorage(keychain).persistSession(_session);
    // The next launch.
    final storage = SecureSessionStorage(keychain);
    await storage.initialize();
    expect(await storage.accessToken(), _session);
  });
}
