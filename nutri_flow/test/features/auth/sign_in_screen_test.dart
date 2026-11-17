import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/app.dart';
import 'package:nutri_flow/features/auth/sign_in_screen.dart';
import 'package:nutri_flow/routing/app_shell.dart';

import '../../support/app_harness.dart';

/// A sign-in that fails with something other than an `AuthFailure` (a TLS
/// error the service did not map).
class _UnmappedFailureAuth extends FakeAuthService {
  _UnmappedFailureAuth() : super(signedIn: false);

  @override
  Future<void> signIn({required String email, required String password}) =>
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

  testWidgets('an unexpected sign-in failure is shown, not dropped', (
    tester,
  ) async {
    setWindow(tester, phone);
    await tester.pumpWidget(
      inkApp(home: const AppEntrance(), auth: _UnmappedFailureAuth()),
    );
    await settleInk(tester);
    await _type(tester, 'البريد الإلكتروني', 'lina@clinic.io');
    await _type(tester, 'كلمة المرور', 'correct-horse-9');
    await tester.tap(find.text('دخول'));
    await settleInk(tester);
    expect(find.text('تعذّر الإكمال. أعد المحاولة بعد قليل.'), findsOneWidget);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
  });
}
