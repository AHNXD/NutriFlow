/// Compile-time configuration, provided via `--dart-define` (see README for
/// the exact run/build commands). Keeping these as `String.fromEnvironment`
/// means no secrets ever get bundled into source control or into a `.env`
/// asset shipped inside the app package.
class Env {
  Env._();

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Base URL of the FastAPI PDF service, e.g. https://nutriflow-pdf.onrender.com
  static const pdfServiceUrl = String.fromEnvironment('PDF_SERVICE_URL');

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Configured, and safe to send a sign-in token to: https, or plain http
  /// only to this machine (local development).
  static bool get isPdfServiceConfigured => isServiceUrlSecure(pdfServiceUrl);

  static bool isServiceUrlSecure(String url) {
    final u = Uri.tryParse(url);
    if (u == null || u.host.isEmpty) return false;
    if (u.scheme == 'https') return true;
    return u.scheme == 'http' &&
        const {'localhost', '127.0.0.1', '10.0.2.2'}.contains(u.host);
  }
}
