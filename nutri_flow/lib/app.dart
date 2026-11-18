import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/config/env.dart';
import 'package:nutri_flow/data/providers/dietitian_profile_providers.dart';
import 'package:nutri_flow/features/admin/admin_shell.dart';
import 'package:nutri_flow/features/auth/session_gate.dart';
import 'package:nutri_flow/features/onboarding/onboarding_screen.dart';
import 'package:nutri_flow/features/onboarding/setup_screen.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/routing/app_shell.dart';
import 'package:nutri_flow/theme/appearance.dart';
import 'package:nutri_flow/theme/ink_theme.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/states.dart';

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
/// admins the admin area, everyone else the sign-in screens.
class AppEntrance extends StatelessWidget {
  const AppEntrance({super.key});

  @override
  Widget build(BuildContext context) => SessionGate(
    dietitian: (_) => const _FirstRunGate(),
    admin: (_) => const AdminShell(),
  );
}

/// Shows onboarding once per session when the clinic has no name yet (the
/// name prints on every PDF). "Later" skips it until the next launch: the
/// app has no local settings store to remember the choice in.
class _FirstRunGate extends ConsumerStatefulWidget {
  const _FirstRunGate();

  @override
  ConsumerState<_FirstRunGate> createState() => _FirstRunGateState();
}

class _FirstRunGateState extends ConsumerState<_FirstRunGate> {
  bool _skipped = false;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(dietitianProfileProvider);
    // Neither screen until the first load answers: the home screen must
    // not flash (and start its own loads) before onboarding replaces it.
    if (!profile.hasValue && !profile.hasError) {
      return Scaffold(
        body: Center(
          child: DelayedReveal(
            child: CircularProgressIndicator(color: context.ink.inkMuted),
          ),
        ),
      );
    }
    // Only once the profile has loaded: a failed load does not send the
    // user to onboarding.
    final needsName =
        profile.hasValue && (profile.valueOrNull?.name?.trim().isEmpty ?? true);
    if (needsName && !_skipped) {
      return OnboardingScreen(onDone: () => setState(() => _skipped = true));
    }
    return const AppShell();
  }
}
