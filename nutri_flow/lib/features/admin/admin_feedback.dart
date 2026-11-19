import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nutri_flow/data/repositories/image_upload.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/admin_service.dart';
import 'package:nutri_flow/services/debug_log.dart';

/// What went wrong with an admin call, in words. Typed failure codes map
/// to messages here, in the widget layer; anything else reads as a server
/// error.
String adminFailureText(Object error, AppLocalizations l10n) => switch (error) {
  AdminFailure(:final code) => switch (code) {
    AdminFailureCode.emailTaken => l10n.adminErrorEmailTaken,
    AdminFailureCode.packageInUse => l10n.adminErrorPackageInUse,
    AdminFailureCode.packageInactive => l10n.adminErrorPackageInactive,
    AdminFailureCode.notFound => l10n.adminErrorNotFound,
    AdminFailureCode.invalidRequest => l10n.adminErrorInvalidRequest,
    AdminFailureCode.rateLimited => l10n.adminErrorRateLimited,
    AdminFailureCode.forbidden => l10n.adminErrorForbidden,
    AdminFailureCode.serviceNotConfigured => l10n.authServiceNotConfigured,
    AdminFailureCode.network => l10n.authNetwork,
    AdminFailureCode.timeout => l10n.adminErrorTimeout,
    AdminFailureCode.unknown => l10n.adminErrorUnknown,
  },
  ImageUploadFailure(:final code) => switch (code) {
    ImageUploadFailureCode.tooLarge => l10n.widgetsErrorImageTooLarge,
    ImageUploadFailureCode.notAnImage => l10n.widgetsErrorNotAnImage,
  },
  _ => l10n.adminErrorUnknown,
};

/// Says [message] in a snackbar, replacing the one showing.
void showAdminMessage(ScaffoldMessengerState messenger, String message) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Logs [error] (debug builds) and says it in a snackbar.
void showAdminFailure(
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  Object error,
  StackTrace stack, {
  required String during,
}) {
  debugLog('admin: $during failed: $error\n$stack');
  showAdminMessage(messenger, adminFailureText(error, l10n));
}

/// Runs [action] for a tap. A failure is logged and said through
/// [messenger], never dropped; the tap itself returns at once.
void runOrSay(
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  Future<void> Function() action, {
  required String during,
}) => unawaited(_runOrSay(messenger, l10n, action, during));

Future<void> _runOrSay(
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  Future<void> Function() action,
  String during,
) async {
  try {
    await action();
  } on Exception catch (e, s) {
    showAdminFailure(messenger, l10n, e, s, during: during);
  }
}

/// Pull-to-refresh that says when it failed. The list keeps what it
/// showed; without this the failure would end the spinner silently.
Future<void> refreshOrSay(
  BuildContext context,
  Future<void> Function() reload,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  try {
    await reload();
  } on Exception catch (e, s) {
    showAdminFailure(messenger, l10n, e, s, during: 'refresh');
  }
}

/// Closes the sheet [route] with [result] when it is still the one
/// showing, and says whether it did. A sheet swiped away while its call
/// ran is gone already: popping then would close the page beneath it.
bool closeIfShowing<T>(NavigatorState nav, Route<T>? route, [T? result]) {
  if (route == null || !route.isCurrent) return false;
  nav.pop(result);
  return true;
}
