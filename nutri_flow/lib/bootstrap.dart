import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/app.dart';
import 'package:nutri_flow/config/env.dart';
import 'package:nutri_flow/features/auth/account_scope.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/services/pdf_style_store.dart';
import 'package:nutri_flow/services/supabase_client.dart';
import 'package:nutri_flow/theme/appearance.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The composition root: registers licences, connects Supabase when the
/// build is configured, restores the saved appearance (and opens the PDF
/// style memory), then runs the app.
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
  final appearance = await openAppearanceStore();
  // The last PDF design and colour, per user, for the export sheet.
  final pdfStyle = await openPdfStyleStore();
  final overrides = [
    appearanceStoreProvider.overrideWithValue(appearance),
    pdfStyleStoreProvider.overrideWithValue(pdfStyle),
  ];
  const app = NutriFlowApp();
  // Each signed-in user gets a fresh provider container (AccountScope).
  runApp(
    auth == null
        ? ProviderScope(overrides: overrides, child: app)
        : AccountScope(auth: auth, overrides: overrides, child: app),
  );
}

/// The saved look, or none when the device store cannot be opened: the app
/// then starts in the system look and the choice lasts for the session,
/// instead of a blank screen before the first frame.
Future<AppearanceStore?> openAppearanceStore({
  Future<AppearanceStore> Function() open = AppearanceStore.open,
}) async {
  try {
    return await open();
  } on Exception catch (e) {
    debugLog('appearance store unavailable: ${e.runtimeType}');
    return null;
  }
}

/// The remembered PDF choices, or none when the device store cannot be
/// opened: the export sheet then starts from each plan's own style.
Future<PdfStyleStore?> openPdfStyleStore({
  Future<PdfStyleStore> Function() open = PdfStyleStore.open,
}) async {
  try {
    return await open();
  } on Exception catch (e) {
    debugLog('pdf style store unavailable: ${e.runtimeType}');
    return null;
  }
}
