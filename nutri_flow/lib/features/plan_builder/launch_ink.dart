import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/widgets/states.dart';

/// Starts [action] from a slot that cannot await: a tap, a menu row, a
/// drop. The future is never dropped: a failure the action does not
/// report itself is logged and shown with [failure].
///
/// Returns void on purpose. A Future here would let `onTap: () => ...`
/// drop it again, and its error with it.
void launchInk(
  BuildContext context,
  Future<Object?> Function() action, {
  String failure = 'تعذّر إتمام العملية.',
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  unawaited(_reportFailure(messenger, action, failure));
}

/// The Undo of a snackbar. The messenger is taken now: the sheet or
/// screen that showed the snackbar may be gone when Undo is tapped. A
/// failed restore is shown, so a deletion never looks undone when it
/// is not.
VoidCallback undoInk(BuildContext context, Future<Object?> Function() restore) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  return () => unawaited(_reportFailure(messenger, restore, 'تعذّر التراجع.'));
}

Future<void> _reportFailure(
  ScaffoldMessengerState? messenger,
  Future<Object?> Function() action,
  String failure,
) async {
  try {
    await action();
  } on Exception catch (e, s) {
    debugLog('plan builder: $failure $e\n$s');
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$failure ${describeError(e)}')));
  }
}
