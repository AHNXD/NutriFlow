import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'buttons.dart';
import 'states.dart';
import 'ui_strings.dart';

/// Confirms an irreversible action.
///
/// [title] names the exact thing: `حذف خطة «سارة أحمد»؟`, never "هل أنت
/// متأكد؟". [confirmLabel] repeats the verb and object (`حذف الخطة`).
/// Cancel has focus when the dialog opens, so Enter cannot delete by
/// accident; Escape and a tap outside cancel. Returns true only on confirm.
Future<bool> confirmDestructive(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String body = UiStrings.destructiveWarning,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => _ConfirmDialog(
      title: title,
      body: body,
      confirmLabel: confirmLabel,
      cancelLabel: UiStrings.cancel,
    ),
  );
  return result ?? false;
}

/// Asks before leaving a form with unsaved edits. True means discard.
Future<bool> confirmDiscard(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => const _ConfirmDialog(
      title: UiStrings.discardTitle,
      body: UiStrings.discardBody,
      confirmLabel: UiStrings.discardChanges,
      cancelLabel: UiStrings.keepEditing,
    ),
  );
  return result ?? false;
}

class _ConfirmDialog extends StatelessWidget {
  const _ConfirmDialog({
    required this.title,
    required this.body,
    required this.confirmLabel,
    required this.cancelLabel,
  });

  final String title;
  final String body;
  final String confirmLabel;
  final String cancelLabel;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return AlertDialog(
      title: Text(title),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: m.emptyStateMaxWidth),
        child: Text(body),
      ),
      actionsPadding: EdgeInsetsDirectional.fromSTEB(m.s6, 0, m.s6, m.s6),
      actions: [
        Wrap(
          spacing: m.s2,
          runSpacing: m.s2,
          alignment: WrapAlignment.end,
          children: [
            AppButton.secondary(
              label: cancelLabel,
              autofocus: true, // focus-ok: Cancel is the safe default
              onPressed: () => Navigator.of(context).pop(false),
            ),
            AppButton.danger(
              label: confirmLabel,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ],
    );
  }
}

enum FeedbackKind {
  /// An action completed ("حُفظت الوجبة").
  success,

  /// Something to know, with no verdict — a delete with Undo.
  info,

  error,
}

/// A short message at the bottom of the screen after an action: "حُفظت
/// الوجبة" or a failure with a retry. Errors stay until dismissed or retried;
/// confirmations leave on their own.
///
/// [actionLabel] + [onAction] add a different action, e.g. "تراجع" (Undo)
/// after a delete. Under a screen reader the message stays up longer.
void showFeedback(
  BuildContext context,
  String message, {
  FeedbackKind kind = FeedbackKind.success,
  VoidCallback? onRetry,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final p = context.palette;
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final longer = MediaQuery.accessibleNavigationOf(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        persist: kind == FeedbackKind.error && onRetry != null,
        duration: longer ? context.motion.long * 100 : context.motion.long * 20,
        showCloseIcon: kind == FeedbackKind.error,
        closeIconColor: p.onInverseSurface,
        content: Row(
          children: [
            if (kind != FeedbackKind.info) ...[
              Icon(
                kind == FeedbackKind.error
                    ? Icons.error_outline
                    : Icons.check_circle_outline,
                color: p.onInverseSurface,
                size: context.metrics.iconMedium,
              ),
              SizedBox(width: context.metrics.s3),
            ],
            Expanded(child: Text(message)),
          ],
        ),
        action: onRetry != null
            ? SnackBarAction(label: UiStrings.retry, onPressed: onRetry)
            : actionLabel != null && onAction != null
            ? SnackBarAction(label: actionLabel, onPressed: onAction)
            : null,
      ),
    );
}

/// Runs [action]; on failure shows "[failure] + plain reason" with a retry.
/// Returns whether it succeeded.
Future<bool> runWithFeedback(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
  String failure = UiStrings.saveFailed,
}) async {
  try {
    await action();
    if (success != null && context.mounted) showFeedback(context, success);
    return true;
  } catch (e) {
    if (context.mounted) {
      showFeedback(
        context,
        '$failure ${friendlyMessage(e)}',
        kind: FeedbackKind.error,
        onRetry: () => runWithFeedback(
          context,
          action,
          success: success,
          failure: failure,
        ),
      );
    }
    return false;
  }
}
