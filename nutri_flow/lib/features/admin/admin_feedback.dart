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
  AdminFailure(code: AdminFailureCode.notFound) => 'الحساب غير موجود.',
  AdminFailure(code: AdminFailureCode.forbidden) => 'هذه العملية للمسؤول فقط.',
  AdminFailure(code: AdminFailureCode.serviceNotConfigured) =>
    'هذه النسخة غير متصلة بخدمة الحسابات.',
  AdminFailure(code: AdminFailureCode.network) =>
    'لا اتصال بالإنترنت. تحقق من الشبكة ثم أعد المحاولة.',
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
