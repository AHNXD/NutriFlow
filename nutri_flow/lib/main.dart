import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/env.dart';
import 'services/auth_service.dart';
import 'services/supabase_client_provider.dart';
import 'ui/appearance.dart';
import 'ui/ink_app.dart';
import 'ui/session/account_scope.dart';

Future<void> main() async {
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
  // Each signed-in user gets a fresh provider container (AccountScope).
  Widget scoped(Widget app, List<Override> overrides) => auth == null
      ? ProviderScope(overrides: overrides, child: app)
      : AccountScope(auth: auth, overrides: overrides, child: app);
  // The saved light/dark choice is read before runApp, so the first frame
  // is already in the right theme.
  final appearance = await AppearanceStore.open();
  runApp(
    scoped(const NutriFlowInkApp(), [
      appearanceStoreProvider.overrideWithValue(appearance),
    ]),
  );
}
