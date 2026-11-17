import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The few calls the session store needs from a secure key-value store.
/// The app uses the platform keychain / keystore; tests use a map.
abstract interface class SecureStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class PlatformSecureStore implements SecureStore {
  PlatformSecureStore()
    : _s = const FlutterSecureStorage(
        aOptions: AndroidOptions(encryptedSharedPreferences: true),
        iOptions: IOSOptions(
          accessibility: KeychainAccessibility.first_unlock_this_device,
        ),
        // The file-based keychain: the data-protection keychain needs a
        // signed keychain-access-groups entitlement.
        mOptions: MacOsOptions(useDataProtectionKeyChain: false),
      );

  final FlutterSecureStorage _s;

  @override
  Future<String?> read(String key) => _s.read(key: key);
  @override
  Future<void> write(String key, String value) =>
      _s.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _s.delete(key: key);
}

/// Where Supabase keeps the signed-in session (access + refresh token):
/// the platform's secure storage, never shared preferences or a file.
/// Nothing here logs or exposes the value.
class SecureSessionStorage extends LocalStorage {
  SecureSessionStorage(this._store, {this.key = 'nutriflow.session'});

  final SecureStore _store;
  final String key;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async => (await _read()) != null;

  /// Supabase's name for "the persisted session string".
  @override
  Future<String?> accessToken() => _read();

  // Supabase calls the two writes below from an unawaited auth-state
  // listener, so a throw would only be an uncaught error. Neither failure
  // can be shown to the user; each ends in signing in again.

  /// A session that cannot be saved lasts until the app closes.
  @override
  Future<void> persistSession(String persistSessionString) async {
    try {
      await _store.write(key, persistSessionString);
    } on Exception catch (e) {
      debugLog('session not saved: ${e.runtimeType}');
    }
  }

  /// A session that cannot be deleted is blanked instead, so the next
  /// launch does not sign the user back in.
  @override
  Future<void> removePersistedSession() async {
    try {
      await _store.delete(key);
    } on Exception catch (e) {
      debugLog('session not deleted: ${e.runtimeType}');
      try {
        await _store.write(key, '');
      } on Exception catch (e) {
        debugLog('session not blanked: ${e.runtimeType}');
      }
    }
  }

  /// The saved session, or null (none, blanked, or unreadable).
  Future<String?> _read() async {
    try {
      final value = await _store.read(key);
      return (value == null || value.isEmpty) ? null : value;
    } on Exception catch (e) {
      // A keystore that cannot be read (e.g. restored onto a new device)
      // means signing in again, not a crash. The value is not logged.
      debugLog('session storage unreadable: ${e.runtimeType}');
      try {
        await _store.delete(key);
      } on Exception catch (e) {
        // Nothing more to do: the next read fails the same way and still
        // means signing in again.
        debugLog('session storage not cleared: ${e.runtimeType}');
      }
      return null;
    }
  }
}
