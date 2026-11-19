import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/app.dart';
import 'package:nutri_flow/features/auth/change_password_screen.dart';
import 'package:nutri_flow/features/auth/sign_in_screen.dart';
import 'package:nutri_flow/services/auth_service.dart';

import '../../support/app_harness.dart';

/// A password change that fails with something other than an
/// `AuthFailure`.
class _UnmappedFailureAuth extends FakeAuthService {
  _UnmappedFailureAuth()
    : super(account: sampleDietitian.copyWith(mustChangePassword: true));

  @override
  Future<void> changePassword(String newPassword, {String? currentPassword}) =>
      Future.error(const HandshakeException('bad certificate'));
}

Future<void> _type(WidgetTester tester, String label, String text) async {
  final field = find.descendant(
    of: find
        .ancestor(of: find.text(label), matching: find.byType(Column))
        .first,
    matching: find.byType(TextFormField),
  );
  await tester.enterText(field, text);
  await tester.pump();
}

void main() {
  setUpAll(loadInkFonts);

  testWidgets('an unexpected failure is shown and the form is usable again', (
    tester,
  ) async {
    setWindow(tester, phone);
    await tester.pumpWidget(
      inkApp(home: const AppEntrance(), auth: _UnmappedFailureAuth()),
    );
    await settleInk(tester);
    await _type(tester, 'كلمة المرور الجديدة', 'a-long-new-pass-9');
    await _type(tester, 'تأكيد كلمة المرور', 'a-long-new-pass-9');
    await tester.tap(find.text('حفظ ومتابعة'));
    await settleInk(tester);
    expect(find.text('تعذّر الإكمال. أعد المحاولة بعد قليل.'), findsOneWidget);
    expect(find.byType(ChangePasswordScreen), findsOneWidget);
  });

  testWidgets('an account removed meanwhile signs out with the reason, '
      'instead of leaving the user on a form that cannot work', (tester) async {
    setWindow(tester, phone);
    final auth = FakeAuthService(
      account: sampleDietitian.copyWith(mustChangePassword: true),
    );
    await tester.pumpWidget(inkApp(home: const AppEntrance(), auth: auth));
    await settleInk(tester);
    auth
      ..changeFailure = AuthFailureCode.noAccount
      ..fetchFailure = AuthFailureCode.noAccount;
    await _type(tester, 'كلمة المرور الجديدة', 'a-long-new-pass-9');
    await _type(tester, 'تأكيد كلمة المرور', 'a-long-new-pass-9');
    await tester.tap(find.text('حفظ ومتابعة'));
    await settleInk(tester);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(auth.signOuts, 1);
  });

  Future<void> submit(WidgetTester tester) async {
    await _type(tester, 'كلمة المرور الجديدة', 'a-long-new-pass-9');
    await _type(tester, 'تأكيد كلمة المرور', 'a-long-new-pass-9');
    await tester.tap(find.text('حفظ ومتابعة'));
    await settleInk(tester);
  }

  testWidgets('a session Supabase Auth ended (an admin reset the password) '
      'signs out with the reason, although the database still accepts the '
      'access token', (tester) async {
    setWindow(tester, phone);
    final auth = FakeAuthService(
      account: sampleDietitian.copyWith(mustChangePassword: true),
    );
    await tester.pumpWidget(inkApp(home: const AppEntrance(), auth: auth));
    await settleInk(tester);
    // The backend's 401: the session no longer exists. A recheck through
    // the database still reads the account (fetchFailure stays null).
    auth.changeFailure = AuthFailureCode.sessionExpired;
    await submit(tester);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.text('انتهت الجلسة. سجّل الدخول من جديد.'), findsOneWidget);
    expect(auth.signOuts, 1);
  });

  testWidgets('a change whose answer was lost is not a dead end: the retry '
      'finds the session ended and the user signs in with the new password', (
    tester,
  ) async {
    setWindow(tester, phone);
    final auth = FakeAuthService(
      account: sampleDietitian.copyWith(mustChangePassword: true),
    );
    await tester.pumpWidget(inkApp(home: const AppEntrance(), auth: auth));
    await settleInk(tester);
    // The client timed out; the server finished the change, which ended
    // every session of the account.
    auth.changeFailure = AuthFailureCode.network;
    await submit(tester);
    expect(find.byType(ChangePasswordScreen), findsOneWidget);
    auth.changeFailure = AuthFailureCode.sessionExpired;
    await submit(tester);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(auth.signOuts, 1);
  });
}
