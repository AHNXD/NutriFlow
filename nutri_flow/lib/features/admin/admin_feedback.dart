import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nutri_flow/services/admin_service.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/widgets/states.dart';

/// What went wrong with an admin call, in words.
String adminFailureText(Object error) => switch (error) {
  AdminFailure(code: AdminFailureCode.emailTaken) =>
    'هذا البريد مسجّل لحساب آخر.',
  AdminFailure(code: AdminFailureCode.packageInUse) =>
    'هذه الباقة استُخدمت في اشتراكات، فلا تُحذف. أوقفها بدلًا من ذلك.',
  AdminFailure(code: AdminFailureCode.packageInactive) =>
    'هذه الباقة لم تعد فعّالة. اختر باقة أخرى.',
  AdminFailure(code: AdminFailureCode.notFound) => 'الحساب غير موجود.',
  AdminFailure(code: AdminFailureCode.invalidRequest) =>
    'رفض الخادم بعض البيانات. راجع الحقول ثم أعد المحاولة.',
  AdminFailure(code: AdminFailureCode.rateLimited) =>
    'محاولات كثيرة في وقت قصير. انتظر دقيقة ثم أعد المحاولة.',
  AdminFailure(code: AdminFailureCode.forbidden) => 'هذه العملية للمسؤول فقط.',
  AdminFailure(code: AdminFailureCode.serviceNotConfigured) =>
    'هذه النسخة غير متصلة بخدمة الحسابات.',
  AdminFailure(code: AdminFailureCode.network) =>
    'لا اتصال بالإنترنت. تحقق من الشبكة ثم أعد المحاولة.',
  AdminFailure(code: AdminFailureCode.timeout) =>
    'استغرق الخادم وقتًا طويلًا في الرد. أعد المحاولة.',
  _ => describeError(error),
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
  Object error,
  StackTrace stack, {
  required String during,
}) {
  debugLog('admin: $during failed: $error\n$stack');
  showAdminMessage(messenger, adminFailureText(error));
}

/// Runs [action] for a tap. A failure is logged and said through
/// [messenger], never dropped; the tap itself returns at once.
void runOrSay(
  ScaffoldMessengerState messenger,
  Future<void> Function() action, {
  required String during,
}) => unawaited(_runOrSay(messenger, action, during));

Future<void> _runOrSay(
  ScaffoldMessengerState messenger,
  Future<void> Function() action,
  String during,
) async {
  try {
    await action();
  } on Exception catch (e, s) {
    showAdminFailure(messenger, e, s, during: during);
  }
}

/// Pull-to-refresh that says when it failed. The list keeps what it
/// showed; without this the failure would end the spinner silently.
Future<void> refreshOrSay(
  BuildContext context,
  Future<void> Function() reload,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await reload();
  } on Exception catch (e, s) {
    showAdminFailure(messenger, e, s, during: 'refresh');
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
