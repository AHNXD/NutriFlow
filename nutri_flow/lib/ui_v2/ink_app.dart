import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';
import '../providers/dietitian_profile_providers.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/onboarding/setup_screen.dart';
import 'shell/ink_shell.dart';
import 'theme/ink_theme.dart';

/// The Fresh Ink app. Arabic, right to left, light/dark from the system.
class NutriFlowInkApp extends StatelessWidget {
  const NutriFlowInkApp({super.key, this.home});

  /// Overrides the start screen (tests).
  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NutriFlow',
      debugShowCheckedModeBanner: false,
      theme: buildInkTheme(Brightness.light),
      darkTheme: buildInkTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      themeAnimationStyle: AnimationStyle.noAnimation,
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
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home:
          home ??
          (Env.isSupabaseConfigured
              ? const _FirstRunGate()
              : const SetupScreen()),
    );
  }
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
