import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Why a build's Supabase settings cannot be used. The app then opens on
/// the setup screen instead of connecting.
enum SupabaseConfigProblem {
  /// SUPABASE_URL or SUPABASE_ANON_KEY was not given at build time.
  missing,

  /// SUPABASE_URL is not an https URL with a host (plain http is accepted
  /// only for this machine, and only in debug builds).
  insecureUrl,

  /// SUPABASE_ANON_KEY is not a key meant to ship inside an app: a secret
  /// (`sb_secret_...`), a service-role JWT, or something else entirely. A
  /// secret key in an app bypasses every row-level security rule for
  /// anyone who unpacks the app.
  notPublishableKey,
}

/// Compile-time configuration, provided via `--dart-define` (see README for
/// the exact run/build commands). Keeping these as `String.fromEnvironment`
/// means no secrets ever get bundled into source control or into a `.env`
/// asset shipped inside the app package.
///
/// A value the app must not use (an http URL, a secret key) counts as not
/// configured: the app shows the setup screen rather than sending tokens
/// in clear text or shipping a key that bypasses row-level security.
class Env {
  Env._();

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// The project's publishable key (`sb_publishable_...`), or the legacy
  /// JWT anon key. Never the secret / service-role key.
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Base URL of the FastAPI PDF service, e.g. https://nutriflow-pdf.onrender.com
  static const pdfServiceUrl = String.fromEnvironment('PDF_SERVICE_URL');

  static bool get isSupabaseConfigured {
    final problem = supabaseConfigProblem(supabaseUrl, supabaseAnonKey);
    _warnOnce(problem);
    return problem == null;
  }

  /// Configured, and safe to send a sign-in token to: https, or plain http
  /// only to this machine in a debug build (local development).
  static bool get isPdfServiceConfigured => isServiceUrlSecure(pdfServiceUrl);

  /// Whether [url] is an https URL with a host. Plain http passes only for
  /// this machine (`localhost`, `127.0.0.1`, the Android emulator's
  /// `10.0.2.2`) and only when [allowLocalHttp] is set, which by default it
  /// is in debug builds only: a release build never sends a token in clear
  /// text, wherever it points.
  static bool isServiceUrlSecure(
    String url, {
    bool allowLocalHttp = kDebugMode,
  }) {
    final u = Uri.tryParse(url.trim());
    if (u == null || u.host.isEmpty || u.userInfo.isNotEmpty) return false;
    if (u.scheme == 'https') return true;
    return allowLocalHttp &&
        u.scheme == 'http' &&
        const {'localhost', '127.0.0.1', '10.0.2.2'}.contains(u.host);
  }

  /// Whether [key] is meant to be public: a publishable key
  /// (`sb_publishable_...`) or a legacy JWT whose `role` claim is `anon`.
  /// A secret key (`sb_secret_...`), a `service_role` JWT, an unreadable
  /// JWT or any other text is refused.
  static bool isPublishableKey(String key) {
    final k = key.trim();
    if (k.startsWith('sb_publishable_')) {
      return k.length > 'sb_publishable_'.length;
    }
    return _jwtRole(k) == 'anon';
  }

  /// What stops [url] and [key] from being used, or null when they can be.
  static SupabaseConfigProblem? supabaseConfigProblem(
    String url,
    String key, {
    bool allowLocalHttp = kDebugMode,
  }) {
    if (url.trim().isEmpty || key.trim().isEmpty) {
      return SupabaseConfigProblem.missing;
    }
    if (!isServiceUrlSecure(url, allowLocalHttp: allowLocalHttp)) {
      return SupabaseConfigProblem.insecureUrl;
    }
    if (!isPublishableKey(key)) return SupabaseConfigProblem.notPublishableKey;
    return null;
  }

  /// The `role` claim of a JWT, or null when [token] is not one.
  static String? _jwtRole(String token) {
    final parts = token.split('.');
    if (parts.length != 3) return null;
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (payload is! Map<String, Object?>) return null;
      final role = payload['role'];
      return role is String ? role : null;
    } on FormatException {
      return null;
    }
  }

  static bool _warned = false;

  /// Says loudly, in debug builds only, that settings were given but
  /// refused: otherwise the setup screen looks like the values were never
  /// passed. Names the setting, never its value (it may be a secret key).
  static void _warnOnce(SupabaseConfigProblem? problem) {
    if (!kDebugMode || _warned) return;
    final message = switch (problem) {
      null || SupabaseConfigProblem.missing => null,
      SupabaseConfigProblem.insecureUrl =>
        'SUPABASE_URL must be an https URL (plain http only to this '
            'machine, in debug builds).',
      SupabaseConfigProblem.notPublishableKey =>
        'SUPABASE_ANON_KEY is not a publishable key. Use the '
            'sb_publishable_ key (or the legacy anon JWT), never the secret '
            'or service_role key: it bypasses row-level security.',
    };
    if (message == null) return;
    _warned = true;
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: StateError('build configuration refused: $message'),
        library: 'nutri_flow config',
        context: ErrorDescription('opening the setup screen instead'),
      ),
    );
  }
}
