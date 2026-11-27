import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:nutri_flow/data/providers/session_gate_observer.dart';
import 'package:nutri_flow/data/repositories/exchange_food_repository.dart';
import 'package:nutri_flow/data/repositories/image_upload.dart';
import 'package:nutri_flow/data/repositories/patient_repository.dart';
import 'package:nutri_flow/l10n/app_failures.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/admin_service.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/services/haptics.dart';
import 'package:nutri_flow/services/pdf_export_service.dart';
import 'package:nutri_flow/services/pdf_share_service.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/auth_notice.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/ink_l10n.dart';

/// Empty state: one line and one action. No illustration.
class InkEmpty extends StatelessWidget {
  const InkEmpty({
    required this.line,
    super.key,
    this.actionLabel,
    this.onAction,
    this.actionIcon = InkIcons.plus,
  });

  final String line;
  final String? actionLabel;
  final VoidCallback? onAction;
  final InkIcons actionIcon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        vertical: InkSpace.s8,
        horizontal: InkSpace.s2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(line, style: context.type.section),
          if (actionLabel != null) ...[
            const SizedBox(height: InkSpace.s4),
            InkButton(
              label: actionLabel!,
              icon: actionIcon,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}

/// Inline error: what failed, in words, and retry. Sits where the content
/// would have been.
class InkErrorInline extends StatelessWidget {
  const InkErrorInline({
    required this.title,
    required this.error,
    required this.onRetry,
    super.key,
  });

  final String title;
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = inkL10n(context);
    final c = context.ink;
    final t = context.type;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: InkSpace.cardRadius,
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(InkSpace.s4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.danger.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: InkIcon(InkIcons.offline, color: c.dangerText),
              ),
              const SizedBox(width: InkSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: t.bodyStrong),
                    Text(
                      describeError(error, l10n),
                      style: t.caption.copyWith(color: c.inkMuted),
                    ),
                    const SizedBox(height: InkSpace.s3),
                    InkButton.secondary(
                      label: l10n.actionRetry,
                      icon: InkIcons.retry,
                      compact: true,
                      onPressed: onRetry,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A sentence a dietitian can act on, never a stack trace: each typed
/// failure has its own message, and nothing of the exception's or the
/// server's text is shown.
///
/// Pass [l10n] (`AppLocalizations.of(context)`); without it the message is
/// in the app's default language, Arabic.
String describeError(Object error, [AppLocalizations? l10n]) {
  final t = l10n ?? inkFallbackL10n;
  switch (error) {
    case PdfServiceNotConfiguredException():
      return t.widgetsErrorPdfNotConfigured;
    case PdfExportFailure():
      return error.message(t);
    case PdfShareFailure():
      return error.message(t);
    case AuthFailure(:final code):
      return authFailureText(t, code);
    case AdminFailure(:final code):
      return switch (code) {
        AdminFailureCode.network => t.authNetwork,
        AdminFailureCode.timeout => t.widgetsErrorTimeout,
        AdminFailureCode.rateLimited => t.authRateLimited,
        AdminFailureCode.serviceNotConfigured => t.authServiceNotConfigured,
        _ => t.widgetsErrorServer,
      };
    case MeasurementFailure(:final code):
      return switch (code) {
        MeasurementFailureCode.rejected => t.measureRejected,
        MeasurementFailureCode.entriesFull => t.measureEntriesFull,
        MeasurementFailureCode.fieldsFull => t.measureFieldsFull,
        MeasurementFailureCode.duplicateLabel => t.measureDuplicateLabel,
      };
    case FoodNoLongerSharedException():
      return t.widgetsErrorFoodNoLongerShared;
    case ImageUploadFailure(:final code):
      return switch (code) {
        ImageUploadFailureCode.tooLarge => t.widgetsErrorImageTooLarge,
        ImageUploadFailureCode.notAnImage => t.widgetsErrorNotAnImage,
      };
    case SocketException() || http.ClientException():
      return t.authNetwork;
    case TimeoutException():
      return t.widgetsErrorTimeout;
  }
  switch (gateCodeOf(error)) {
    case 'subscription_expired':
      return t.widgetsErrorSubscriptionExpired;
    case 'account_disabled':
      return t.widgetsErrorAccountDisabled;
    case 'password_change_required':
      return t.widgetsErrorPasswordChangeRequired;
    case 'no_account':
      return t.widgetsErrorNoAccount;
  }
  // A network failure wrapped by a client library (its type is not ours
  // to name) is still a network failure. The text only classifies; it is
  // never shown.
  final s = error.toString().toLowerCase();
  if (s.contains('socket') ||
      s.contains('network') ||
      s.contains('clientexception') ||
      s.contains('failed host lookup') ||
      s.contains('offline')) {
    return t.authNetwork;
  }
  if (s.contains('timeout')) return t.widgetsErrorTimeout;
  return t.widgetsErrorServer;
}

/// A placeholder block in the real layout's shape. Pulses gently; holds
/// still under reduced motion.
class Skeleton extends StatefulWidget {
  const Skeleton({
    super.key,
    this.width,
    this.height = 16,
    this.radius = InkSpace.innerRadius,
    this.onBrand = false,
  });

  final double? width;
  final double height;
  final BorderRadius radius;
  final bool onBrand;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const InkMotion().count * 2,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Ambient animation: stops under reduced motion and off-screen (the
    // ticker is muted by TickerMode when the route is not current).
    if (context.reduceMotion) {
      _pulse
        ..stop()
        ..value = 0.5;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final base = widget.onBrand ? c.onBrand.withValues(alpha: 0.14) : c.sunken;
    return ExcludeSemantics(
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.55, end: 1).animate(_pulse),
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(color: base, borderRadius: widget.radius),
        ),
      ),
    );
  }
}

/// Runs [action] with feedback: a short message on success (and the
/// commit haptic), a plain-language one on failure. Returns success.
///
/// [onUndo] puts back what [action] changed. It is awaited when the
/// snackbar's Undo is tapped, and a failed restore is said, so a change
/// never looks undone when it is not.
///
/// Only [Exception]s are failures the user is told about. An [Error] is a
/// bug, not an outcome: it propagates rather than being dressed up as a
/// server message.
Future<bool> runInk(
  BuildContext context,
  Future<void> Function() action, {
  required String failure,
  String? success,
  String? undoLabel,
  Future<Object?> Function()? onUndo,
}) async {
  final l10n = inkL10n(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final container = _containerOf(context);
  try {
    await action();
    commitHaptic();
    if (success != null) {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(success),
            action: onUndo == null
                ? null
                : SnackBarAction(
                    label: undoLabel ?? l10n.actionUndo,
                    onPressed: () => unawaited(
                      _reportFailure(
                        messenger,
                        container,
                        l10n,
                        onUndo,
                        l10n.failedUndo,
                      ),
                    ),
                  ),
          ),
        );
    }
    return true;
  } on Exception catch (e, s) {
    debugLog('runInk: $failure $e\n$s');
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(_failureText(l10n, failure, e))));
    if (context.mounted) {
      recheckOnGateError(ProviderScope.containerOf(context, listen: false), e);
    }
    return false;
  }
}

/// Starts [action] from a slot that cannot await: a tap, a menu row, a
/// drop. The future is never dropped: a failure the action does not
/// report itself is logged and shown with [failure] (a general "could
/// not complete" when null).
///
/// Returns void on purpose. A Future here would let `onTap: () => ...`
/// drop it again, and its error with it.
void launchInk(
  BuildContext context,
  Future<Object?> Function() action, {
  String? failure,
}) {
  final l10n = inkL10n(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final container = _containerOf(context);
  unawaited(
    _reportFailure(
      messenger,
      container,
      l10n,
      action,
      failure ?? l10n.widgetsActionFailed,
    ),
  );
}

/// What failed, then why in words.
String _failureText(AppLocalizations l10n, String failure, Object error) =>
    l10n.widgetsFailureWithReason(failure, describeError(error, l10n));

/// The provider container above [context], if any. Taken before an
/// await: the widget that started the action may be gone when it fails.
ProviderContainer? _containerOf(BuildContext context) {
  final scope = context
      .getElementForInheritedWidgetOfExactType<UncontrolledProviderScope>()
      ?.widget;
  return scope is UncontrolledProviderScope ? scope.container : null;
}

/// A refusal of the request gate (a subscription that ran out
/// mid-session) makes the session look again, as in [runInk]: otherwise
/// every drag and Undo would fail one by one, with the app left open.
Future<void> _reportFailure(
  ScaffoldMessengerState? messenger,
  ProviderContainer? container,
  AppLocalizations l10n,
  Future<Object?> Function() action,
  String failure,
) async {
  try {
    await action();
  } on Exception catch (e, s) {
    debugLog('launchInk: $failure $e\n$s');
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(_failureText(l10n, failure, e))));
    // The messenger lives under the account's ProviderScope: while it is
    // mounted, the container has not been disposed by a sign-out.
    if (container != null && (messenger?.mounted ?? false)) {
      recheckOnGateError(container, e);
    }
  }
}

/// Shows [child] only after a short delay, so a fast load never flashes a
/// skeleton.
class DelayedReveal extends StatefulWidget {
  const DelayedReveal({required this.child, super.key});
  final Widget child;
  @override
  State<DelayedReveal> createState() => _DelayedRevealState();
}

class _DelayedRevealState extends State<DelayedReveal> {
  bool _show = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const InkMotion().quick, () {
      if (mounted) setState(() => _show = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _show ? widget.child : const SizedBox.shrink();
}
