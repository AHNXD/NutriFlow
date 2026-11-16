import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/app.dart';
import 'package:nutri_flow/config/env.dart';
import 'package:nutri_flow/features/auth/account_scope.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/services/supabase_client.dart';
import 'package:nutri_flow/theme/appearance.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The composition root: registers licences, connects Supabase when the
/// build is configured, restores the saved appearance, then runs the app.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final (pkg, file) in const [
      ('Alexandria', 'OFL-Alexandria.txt'),
      ('IBM Plex Sans Arabic', 'OFL-IBMPlexSansArabic.txt'),
      ('Lucide', 'LICENSE-lucide.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([
        pkg,
      ], await rootBundle.loadString('assets/fonts/$file'));
    }
  });
  AuthService? auth;
  if (Env.isSupabaseConfigured) {
    await initSupabase();
    auth = SupabaseAuthService(Supabase.instance.client);
  }
  // The saved light/dark choice is read before runApp, so the first frame
  // is already in the right theme.
  final appearance = await AppearanceStore.open();
  final overrides = [appearanceStoreProvider.overrideWithValue(appearance)];
  const app = NutriFlowApp();
  // Each signed-in user gets a fresh provider container (AccountScope).
  runApp(
    auth == null
        ? ProviderScope(overrides: overrides, child: app)
        : AccountScope(auth: auth, overrides: overrides, child: app),
  );
}
