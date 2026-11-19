import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/config/env.dart';
import 'package:nutri_flow/features/admin/admin_shell.dart';
import 'package:nutri_flow/features/auth/session_gate.dart';
import 'package:nutri_flow/features/onboarding/setup_screen.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/routing/app_shell.dart';
import 'package:nutri_flow/theme/appearance.dart';
import 'package:nutri_flow/theme/ink_theme.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';

/// The Fresh Ink app, in Arabic (right to left) or English; light/dark and
/// the language from [appearanceProvider] (saved on the device, read before
/// the first frame).
class NutriFlowApp extends ConsumerWidget {
  const NutriFlowApp({super.key, this.home});

  /// Overrides the start screen (tests).
  final Widget? home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final look = ref.watch(appearanceProvider);
    const motion = InkMotion();
    // Above MaterialApp, the View's MediaQuery carries the OS setting.
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return MaterialApp(
      title: 'NutriFlow',
      debugShowCheckedModeBanner: false,
      theme: buildInkTheme(Brightness.light),
      darkTheme: buildInkTheme(Brightness.dark),
      themeMode: look.mode,
      // Switching mode cross-fades every colour token (they
      // all lerp); under reduced motion it changes in one frame.
      themeAnimationStyle: reduce
          ? AnimationStyle.noAnimation
          : AnimationStyle(duration: motion.change, curve: motion.easeInOut),
      builder: (context, child) {
        // Always a navigator here (the app has a home); the fallback only
        // keeps a missing one from being a crash.
        final page = child ?? const SizedBox.shrink();
        // Reduced motion: touch feedback is an instant highlight, not a
        // spreading ripple.
        if (!MediaQuery.disableAnimationsOf(context)) return page;
        return Theme(
          data: Theme.of(
            context,
          ).copyWith(splashFactory: NoSplash.splashFactory),
          child: page,
        );
      },
      locale: look.language.locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home:
          home ??
          (Env.isSupabaseConfigured
              ? const AppEntrance()
              : const SetupScreen()),
    );
  }
}

/// The signed-in app behind the session gate: dietitians get the app,
/// admins the admin area, everyone else the sign-in screens. A dietitian
/// goes straight in: their clinic profile is set up by the administrator,
/// so there is no first-run step to fill it.
class AppEntrance extends StatelessWidget {
  const AppEntrance({super.key});

  @override
  Widget build(BuildContext context) => SessionGate(
    dietitian: (_) => const AppShell(),
    admin: (_) => const AdminShell(),
  );
}
