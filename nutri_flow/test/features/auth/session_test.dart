import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/app.dart';
import 'package:nutri_flow/config/env.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/data/providers/session_providers.dart';
import 'package:nutri_flow/features/admin/admin_shell.dart';
import 'package:nutri_flow/features/auth/account_scope.dart';
import 'package:nutri_flow/features/auth/change_password_screen.dart';
import 'package:nutri_flow/features/auth/sign_in_screen.dart';
import 'package:nutri_flow/features/auth/subscription_expired_screen.dart';
import 'package:nutri_flow/features/settings/settings_screen.dart';
import 'package:nutri_flow/routing/app_shell.dart';
import 'package:nutri_flow/routing/routes.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/services/secure_session_storage.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/app_harness.dart';

class MapStore implements SecureStore {
  final values = <String, String>{};
  bool broken = false;
  bool undeletable = false;
  bool unwritable = false;

  // What flutter_secure_storage throws for a keystore it cannot open.
  static final _keystoreError = PlatformException(code: 'keystore');

  @override
  Future<String?> read(String key) async {
    if (broken) throw _keystoreError;
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    if (unwritable) throw _keystoreError;
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    if (undeletable) throw _keystoreError;
    values.remove(key);
  }
}

Future<void> pumpGate(WidgetTester tester, FakeAuthService auth) async {
  setWindow(tester, phone);
  await tester.pumpWidget(inkApp(home: const AppEntrance(), auth: auth));
  await settleInk(tester);
}

Future<void> typeInto(WidgetTester tester, String label, String text) async {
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

  group('destinationFor', () {
    test('each session state has exactly one area', () {
      AsyncValue<SessionState> data(SessionState s) => AsyncData(s);
      expect(destinationFor(const AsyncLoading()), SessionDestination.loading);
      expect(
        destinationFor(
          const AsyncError(
            AuthFailure(AuthFailureCode.network),
            StackTrace.empty,
          ),
        ),
        SessionDestination.error,
      );
      expect(
        destinationFor(data(const SignedOut())),
        SessionDestination.signIn,
      );
      expect(
        destinationFor(data(const SignedIn(sampleDietitian))),
        SessionDestination.dietitian,
      );
      expect(
        destinationFor(data(const SignedIn(sampleAdmin))),
        SessionDestination.admin,
      );
      for (final a in [sampleDietitian, sampleAdmin]) {
        expect(
          destinationFor(data(SignedIn(a.copyWith(mustChangePassword: true)))),
          SessionDestination.changePassword,
          reason: 'the password change comes before any area, for every role',
        );
      }
    });
  });

  test('password rules match the backend', () {
    expect(passwordProblem('short'), PasswordProblem.tooShort);
    expect(passwordProblem('12345678901'), PasswordProblem.tooSimple);
    expect(passwordProblem('aaaaabbbbbb'), PasswordProblem.tooSimple);
    expect(passwordProblem('ب' * 40), PasswordProblem.tooLong); // 80 bytes
    expect(passwordProblem('a-long-new-pass-9'), isNull);
  });

  test('tokens go only to an https service (or this machine)', () {
    expect(Env.isServiceUrlSecure('https://pdf.example.com'), isTrue);
    expect(Env.isServiceUrlSecure('http://localhost:8000'), isTrue);
    expect(Env.isServiceUrlSecure('http://10.0.2.2:8000'), isTrue);
    expect(Env.isServiceUrlSecure('http://pdf.example.com'), isFalse);
    expect(Env.isServiceUrlSecure(''), isFalse);
  });

  test('server answers map to failure codes', () {
    expect(
      failureForPasswordResponse(
        422,
        '{"detail":{"code":"password_unchanged"}}',
      ),
      AuthFailureCode.passwordUnchanged,
    );
    expect(
      failureForAuthException('400', 'invalid_credentials'),
      AuthFailureCode.invalidCredentials,
    );
    expect(failureForAuthException('429', null), AuthFailureCode.rateLimited);
    expect(
      failureForGateCode('account_disabled'),
      AuthFailureCode.accountDisabled,
    );
    expect(failureForGateCode('no_account'), AuthFailureCode.noAccount);
    expect(failureForPasswordResponse(200, '{"ok":true}'), isNull);
    expect(
      failureForPasswordResponse(401, '{}'),
      AuthFailureCode.sessionExpired,
    );
    expect(
      failureForPasswordResponse(422, '{"detail":{"code":"password_weak"}}'),
      AuthFailureCode.weakPassword,
    );
    expect(failureForPasswordResponse(429, ''), AuthFailureCode.rateLimited);
    expect(
      failureForPasswordResponse(403, '{"detail":{"code":"account_disabled"}}'),
      AuthFailureCode.accountDisabled,
    );
  });

  group('session storage', () {
    test(
      'the session goes to the secure store, never shared preferences',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = MapStore();
        final storage = SecureSessionStorage(store);
        await storage.initialize();
        expect(await storage.hasAccessToken(), isFalse);
        await storage.persistSession(
          '{"access_token":"a","refresh_token":"r"}',
        );
        expect(await storage.hasAccessToken(), isTrue);
        expect(await storage.accessToken(), contains('refresh_token'));
        final prefs = await SharedPreferences.getInstance();
        for (final k in prefs.getKeys()) {
          expect('${prefs.get(k)}', isNot(contains('refresh')));
        }
        await storage.removePersistedSession();
        expect(store.values, isEmpty);
      },
    );

    test('an unreadable keystore means signing in again', () async {
      final store = MapStore()
        ..values['nutriflow.session'] = 'x'
        ..broken = true;
      final storage = SecureSessionStorage(store);
      expect(await storage.accessToken(), isNull);
      store.broken = false;
      expect(store.values, isEmpty);
    });

    test(
      'a keystore that can be neither read nor cleared: sign in again',
      () async {
        final store = MapStore()
          ..values['nutriflow.session'] = 'x'
          ..broken = true
          ..undeletable = true;
        final storage = SecureSessionStorage(store);
        expect(await storage.accessToken(), isNull);
        expect(await storage.hasAccessToken(), isFalse);
      },
    );

    // Supabase calls these from an unawaited auth-state listener: a throw
    // would be an uncaught error, not something the app could show.
    test('a session that cannot be saved means signing in next launch, '
        'not an uncaught error', () async {
      final store = MapStore()..unwritable = true;
      final storage = SecureSessionStorage(store);
      await storage.persistSession('{"refresh_token":"r"}');
      expect(await storage.hasAccessToken(), isFalse);
    });

    test('sign-out that cannot delete the session still blanks it, so the '
        'next launch is signed out', () async {
      final store = MapStore()
        ..values['nutriflow.session'] = '{"refresh_token":"r"}'
        ..undeletable = true;
      final storage = SecureSessionStorage(store);
      await storage.removePersistedSession();
      expect(await storage.hasAccessToken(), isFalse);
      expect(await storage.accessToken(), isNull);
      expect(store.values['nutriflow.session'], isNot(contains('refresh')));
    });
  });

  testWidgets('signed out: only the sign-in screen is reachable', (
    tester,
  ) async {
    await pumpGate(tester, FakeAuthService(signedIn: false));
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
    expect(find.byType(AdminShell), findsNothing);
  });

  testWidgets(
    'sign in: button waits for both fields; a wrong password says so',
    (tester) async {
      final auth = FakeAuthService(signedIn: false);
      await pumpGate(tester, auth);
      VoidCallback? button() => tester
          .widget<InkButton>(find.widgetWithText(InkButton, 'دخول'))
          .onPressed;
      expect(button(), isNull);
      await typeInto(tester, 'البريد الإلكتروني', 'lina@clinic.io');
      expect(button(), isNull);
      await typeInto(tester, 'كلمة المرور', 'wrong-password');
      expect(button(), isNotNull);
      await tester.tap(find.text('دخول'));
      await settleInk(tester);
      expect(find.text('البريد أو كلمة المرور غير صحيحة.'), findsOneWidget);
      expect(find.byType(AppShell), findsNothing);

      auth.signInFailure = AuthFailureCode.rateLimited;
      await tester.tap(find.text('دخول'));
      await settleInk(tester);
      expect(find.textContaining('محاولات كثيرة'), findsOneWidget);
    },
  );

  testWidgets('sign in as a dietitian opens the app', (tester) async {
    await pumpGate(tester, FakeAuthService(signedIn: false));
    await typeInto(tester, 'البريد الإلكتروني', 'Lina@Clinic.io ');
    await typeInto(tester, 'كلمة المرور', 'correct-horse-9');
    await tester.tap(find.text('دخول'));
    await settleInk(tester);
    expect(find.byType(AppShell), findsOneWidget);
    expect(find.byType(SignInScreen), findsNothing);
  });

  testWidgets('an admin lands in the admin area, not the app', (tester) async {
    await pumpGate(tester, FakeAuthService(account: sampleAdmin));
    expect(find.byType(AdminShell), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
  });

  testWidgets('a temporary password must be changed before anything else', (
    tester,
  ) async {
    final auth = FakeAuthService(
      account: sampleDietitian.copyWith(mustChangePassword: true),
    );
    await pumpGate(tester, auth);
    expect(find.byType(ChangePasswordScreen), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);

    await typeInto(tester, 'كلمة المرور الجديدة', 'a-long-new-pass-9');
    await typeInto(tester, 'تأكيد كلمة المرور', 'a-long-new-pass-8');
    await tester.tap(find.text('حفظ ومتابعة'));
    await settleInk(tester);
    expect(find.text('كلمتا المرور غير متطابقتين.'), findsOneWidget);
    expect(auth.changedPasswords, isEmpty);

    await typeInto(tester, 'تأكيد كلمة المرور', 'a-long-new-pass-9');
    await tester.tap(find.text('حفظ ومتابعة'));
    await settleInk(tester);
    expect(auth.changedPasswords, ['a-long-new-pass-9']);
    expect(find.byType(AppShell), findsOneWidget);
  });

  testWidgets('a disabled account is signed out with the reason', (
    tester,
  ) async {
    final auth = FakeAuthService()
      ..fetchFailure = AuthFailureCode.accountDisabled;
    await pumpGate(tester, auth);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(
      find.text('هذا الحساب موقوف. تواصل مع مسؤول النظام.'),
      findsOneWidget,
    );
    expect(auth.signOuts, 1);
  });

  testWidgets('the sign-out reason reaches the next user container', (
    tester,
  ) async {
    // In the app every user change makes a new provider container: the
    // container that signs out must leave the reason for the next one.
    final auth = FakeAuthService()
      ..fetchFailure = AuthFailureCode.accountDisabled;
    await tester.pumpWidget(
      AccountScope(
        auth: auth,
        child: Consumer(
          builder: (context, ref, _) =>
              Text(switch (ref.watch(sessionProvider).valueOrNull) {
                SignedOut(:final reason) => 'out: ${reason?.name}',
                _ => 'other',
              }, textDirection: TextDirection.ltr),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('out: accountDisabled'), findsOneWidget);
    expect(auth.signOuts, 1);
  });

  testWidgets('offline at start: retry, not a sign-out', (tester) async {
    final auth = FakeAuthService()..fetchFailure = AuthFailureCode.network;
    await pumpGate(tester, auth);
    expect(find.text('تعذّر تحميل حسابك'), findsOneWidget);
    expect(auth.signOuts, 0);
    auth.fetchFailure = null;
    await tester.tap(find.text('إعادة المحاولة'));
    await settleInk(tester);
    expect(find.byType(AppShell), findsOneWidget);
  });

  group('the subscription standing is read again when the app returns', () {
    Future<void> resume(WidgetTester tester) async {
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settleInk(tester);
    }

    const soon = SubscriptionStatus(active: true, daysLeft: 3);

    testWidgets('a renewal clears the ending-soon banner', (tester) async {
      final auth = FakeAuthService()..status = soon;
      await pumpGate(tester, auth);
      expect(find.byType(SubscriptionBanner), findsOneWidget);
      // The admin renews while the app is in the background.
      auth.status = const SubscriptionStatus(active: true, daysLeft: 33);
      await resume(tester);
      expect(find.byType(SubscriptionBanner), findsNothing);
      expect(find.byType(AppShell), findsOneWidget);
    });

    testWidgets('the banner coming and going keeps the app state', (
      tester,
    ) async {
      final auth = FakeAuthService()
        ..status = const SubscriptionStatus(active: true, daysLeft: 8);
      await pumpGate(tester, auth);
      expect(find.byType(SubscriptionBanner), findsNothing);
      final shell = tester.state(find.byType(AppShell));
      // A day later the subscription is ending soon: the banner appears.
      auth.status = const SubscriptionStatus(active: true, daysLeft: 7);
      await resume(tester);
      expect(find.byType(SubscriptionBanner), findsOneWidget);
      expect(tester.state(find.byType(AppShell)), same(shell));
      // The admin renews: the banner goes, the app stays as it was.
      auth.status = const SubscriptionStatus(active: true, daysLeft: 40);
      await resume(tester);
      expect(find.byType(SubscriptionBanner), findsNothing);
      expect(tester.state(find.byType(AppShell)), same(shell));
    });

    testWidgets('offline, the app stays where it was', (tester) async {
      final auth = FakeAuthService()..status = soon;
      await pumpGate(tester, auth);
      await openSettingsFrom(tester);
      auth.fetchFailure = AuthFailureCode.network;
      await resume(tester);
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.text('تعذّر تحميل حسابك'), findsNothing);
      expect(
        find.byType(SubscriptionBanner, skipOffstage: false),
        findsOneWidget,
      );
    });
  });

  testWidgets('signing out closes every open screen', (tester) async {
    final auth = FakeAuthService();
    await pumpGate(tester, auth);
    await openSettingsFrom(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.scrollUntilVisible(
      // Hit-testable, not merely built in the cache extent below the fold.
      find.text('تسجيل الخروج').hitTestable(),
      200,
      scrollable: find
          .descendant(
            of: find.byType(SettingsScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('تسجيل الخروج'));
    await settleInk(tester);
    expect(auth.signOuts, 1);
    expect(find.byType(SettingsScreen), findsNothing);
    expect(find.byType(SignInScreen), findsOneWidget);
  });

  testWidgets('a new user gets a fresh provider container', (tester) async {
    final auth = FakeAuthService(signedIn: false);
    var builds = 0;
    final counted = Provider<int>((ref) => ++builds);
    await tester.pumpWidget(
      AccountScope(
        auth: auth,
        child: Consumer(
          builder: (context, ref, _) =>
              Text('${ref.watch(counted)}', textDirection: TextDirection.ltr),
        ),
      ),
    );
    expect(builds, 1);
    await auth.signIn(email: auth.account.email, password: auth.password);
    await tester.pump();
    expect(builds, 2);
    await auth.signOut();
    await tester.pump();
    expect(builds, 3);
  });
}

Future<void> openSettingsFrom(WidgetTester tester) async {
  final context = tester.element(find.byType(AppShell));
  unawaited(openSettings(context));
  await settleInk(tester);
}
