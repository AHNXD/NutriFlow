import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/env.dart';
import 'l10n/gen/app_localizations.dart';
import 'providers/pdf_preview_providers.dart';
import 'screens/home/setup_required_screen.dart';
import 'services/auth_service.dart';
import 'services/supabase_client_provider.dart';
import 'theme/app_theme.dart';
import 'ui_flag.dart';
import 'ui_v2/appearance.dart';
import 'ui_v2/ink_app.dart';
import 'ui_v2/screens/admin/admin_shell.dart';
import 'ui_v2/session/account_scope.dart';
import 'ui_v2/session/session_gate.dart';
import 'ui_v2/theme/ink_theme.dart';
import 'widgets/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Cairo'], text);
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
  if (!useUiV2) {
    runApp(scoped(const NutriFlowApp(), const []));
    return;
  }
  // The saved light/dark choice is read before runApp, so the first frame
  // is already in the right theme.
  final appearance = await AppearanceStore.open();
  runApp(
    scoped(const NutriFlowInkApp(), [
      appearanceStoreProvider.overrideWithValue(appearance),
      // The PDF follows the app's current colour identity.
      pdfPaletteProvider.overrideWith(
        (ref) => ref.watch(appearanceProvider).palette.name,
      ),
    ]),
  );
}

class NutriFlowApp extends StatelessWidget {
  const NutriFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NutriFlow',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: appThemeMode,
      // Theme changes snap; the tokens' lerp still interpolates correctly
      // if this is ever turned back on.
      themeAnimationStyle: AnimationStyle.noAnimation,
      // Under the OS "reduce motion" setting, touch feedback is an instant
      // highlight instead of a spreading ripple.
      builder: (context, child) {
        if (!MediaQuery.disableAnimationsOf(context)) return child!;
        final theme = Theme.of(context);
        return Theme(
          data: theme.copyWith(splashFactory: NoSplash.splashFactory),
          child: child!,
        );
      },
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Env.isSupabaseConfigured
          ? SessionGate(
              dietitian: (_) => const AppShell(),
              admin: (context) => _inLegacy(context, const AdminShell()),
              frame: (child) => Builder(builder: (c) => _inLegacy(c, child)),
            )
          : const SetupRequiredScreen(),
    );
  }
}

/// The sign-in and admin screens are Fresh Ink; inside the legacy app they
/// get its theme.
Widget _inLegacy(BuildContext context, Widget child) =>
    Theme(data: buildInkTheme(Theme.of(context).brightness), child: child);
