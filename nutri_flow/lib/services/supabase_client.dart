import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/config/env.dart';
import 'package:nutri_flow/services/secure_session_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Call once from `main()` before `runApp`. No-ops (throws) if the app was
/// built without `--dart-define=SUPABASE_URL=...` — callers should check
/// `Env.isSupabaseConfigured` first and show the setup screen instead.
Future<void> initSupabase() async {
  await Supabase.initialize(
    url: Env.supabaseUrl,
    // Named `anonKey` in the Supabase dashboard's older "API keys" UI;
    // supabase_flutter's parameter is `publishableKey` in newer versions —
    // same value, new name (see Env.supabaseAnonKey doc comment).
    publishableKey: Env.supabaseAnonKey,
    // The session (access + refresh token) lives in the platform's secure
    // storage; the access token is refreshed before it expires.
    authOptions: FlutterAuthClientOptions(
      localStorage: SecureSessionStorage(PlatformSecureStore()),
      // Sign-in is by password only: no magic link or OAuth comes back
      // through a URL. Left on, a crafted link (a web URL fragment) could
      // sign the user into someone else's account.
      detectSessionInUri: false,
    ),
    // No client logging: it would print auth events.
    debug: false,
  );
}

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});
