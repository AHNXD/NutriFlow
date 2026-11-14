import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';
import '../l10n/gen/app_localizations.dart';
import '../providers/dietitian_profile_providers.dart';
import 'appearance.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/admin/admin_shell.dart';
import 'screens/onboarding/setup_screen.dart';
import 'session/session_gate.dart';
import 'shell/ink_shell.dart';
import 'theme/ink_theme.dart';
import 'theme/ink_tokens.dart';

/// The Fresh Ink app. Arabic, right to left; light/dark and palette from
/// [appearanceProvider] (saved on the device, read before the first frame).
class NutriFlowInkApp extends ConsumerWidget {
  const NutriFlowInkApp({super.key, this.home});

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
      theme: buildInkTheme(Brightness.light, palette: look.palette),
      darkTheme: buildInkTheme(Brightness.dark, palette: look.palette),
      themeMode: look.mode,
      // Switching mode or palette cross-fades every colour token (they
      // all lerp); under reduced motion it changes in one frame.
      themeAnimationStyle: reduce
          ? AnimationStyle.noAnimation
          : AnimationStyle(duration: motion.change, curve: motion.easeInOut),
      builder: (context, child) {
        // Reduced motion: touch feedback is an instant highlight, not a
        // spreading ripple.
        if (!MediaQuery.disableAnimationsOf(context)) return child!;
        return Theme(
          data: Theme.of(
            context,
          ).copyWith(splashFactory: NoSplash.splashFactory),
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
      home:
          home ??
          (Env.isSupabaseConfigured
              ? const InkEntrance()
              : const SetupScreen()),
    );
  }
}

/// The signed-in app behind the session gate: dietitians get the app,
/// admins the admin area, everyone else the sign-in screens.
class InkEntrance extends StatelessWidget {
  const InkEntrance({super.key});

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
    final needsName =
        profile.hasValue && (profile.value?.name?.trim().isEmpty ?? true);
    if (needsName && !_skipped) {
      return OnboardingScreen(onDone: () => setState(() => _skipped = true));
    }
    return const InkShell();
  }
}
