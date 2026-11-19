import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/data/providers/session_providers.dart';
import 'package:nutri_flow/features/auth/change_password_screen.dart';
import 'package:nutri_flow/features/auth/sign_in_screen.dart';
import 'package:nutri_flow/features/auth/subscription_expired_screen.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/brand.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/states.dart';

/// The app's only entrance. Shows exactly one area for the session
/// ([destinationFor]); when the area changes (signed out, password changed,
/// role), everything pushed on top — screens, sheets, dialogs — is closed,
/// so no screen of one area stays reachable from another.
class SessionGate extends ConsumerWidget {
  const SessionGate({required this.dietitian, required this.admin, super.key});

  final WidgetBuilder dietitian;
  final WidgetBuilder admin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(sessionProvider, (prev, next) {
      if (prev == null) return;
      if (destinationFor(prev) != destinationFor(next)) {
        Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
      }
    });
    final session = ref.watch(sessionProvider);
    final destination = destinationFor(session);
    final child = switch (destination) {
      SessionDestination.loading => const _Waiting(),
      SessionDestination.error => _SessionError(
        error: session.error ?? const Object(),
      ),
      SessionDestination.signIn => SignInScreen(
        reason: switch (session.valueOrNull) {
          SignedOut(:final reason) => reason,
          _ => null,
        },
      ),
      SessionDestination.changePassword => const ChangePasswordScreen(),
      SessionDestination.subscriptionExpired =>
        const SubscriptionExpiredScreen(),
      SessionDestination.admin => admin(context),
      SessionDestination.dietitian => SubscriptionFrame(
        child: dietitian(context),
      ),
    };
    return KeyedSubtree(key: ValueKey(destination), child: child);
  }
}

/// While the saved session is read at launch: the app tile where the
/// native launch screen had it, so the hand-over is seamless; a spinner
/// below it only if the wait runs long.
class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      alignment: Alignment.center,
      children: [
        const BrandTile(),
        Align(
          alignment: const Alignment(0, 0.5),
          child: DelayedReveal(
            child: CircularProgressIndicator(color: context.ink.inkMuted),
          ),
        ),
      ],
    ),
  );
}

/// Signed in, but the account could not be read (offline, server down).
class _SessionError extends ConsumerWidget {
  const _SessionError({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(sessionProvider.notifier);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: InkWidth(
            max: InkSpace.maxForm,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkErrorInline(
                  title: l10n.sessionErrorTitle,
                  error: error is AuthFailure
                      ? error
                      : const AuthFailure(AuthFailureCode.unknown),
                  onRetry: () => unawaited(notifier.retry()),
                ),
                const SizedBox(height: InkSpace.s4),
                InkButton.ghost(
                  label: l10n.signOutAction,
                  onPressed: () => unawaited(notifier.signOut()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The dietitian app, under the ending-soon banner when there is one. The
/// standing is read again whenever the app returns to the foreground, so
/// a renewal (or a lapse) shows without signing in again.
class SubscriptionFrame extends ConsumerStatefulWidget {
  const SubscriptionFrame({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<SubscriptionFrame> createState() => _SubscriptionFrameState();
}

class _SubscriptionFrameState extends ConsumerState<SubscriptionFrame> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      // Never throws (SessionNotifier.refreshStatus).
      onResume: () =>
          unawaited(ref.read(sessionProvider.notifier).refreshStatus()),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final soon = ref.watch(
      subscriptionStatusProvider.select((s) => s?.endingSoon ?? false),
    );
    // The same tree shape with or without the banner: a child that moved
    // in the tree would be built anew, losing the tab, the searches and a
    // skipped onboarding whenever the standing changes on resume.
    return Column(
      children: [
        if (soon) const SubscriptionBanner() else const SizedBox.shrink(),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: soon,
            child: widget.child,
          ),
        ),
      ],
    );
  }
}
