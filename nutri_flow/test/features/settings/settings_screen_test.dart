import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/data/providers/session_providers.dart';
import 'package:nutri_flow/features/settings/settings_screen.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/theme/appearance.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/profile_card.dart';

import '../../support/app_harness.dart';

/// Sign-out that cannot reach the device's session store.
class _SignOutFails extends FakeAuthService {
  @override
  Future<void> signOut({SignOutReason? reason}) async =>
      throw Exception('secure storage unavailable');
}

/// A history that cannot be read until [failing] is cleared.
class _HistoryFails extends FakeAuthService {
  bool failing = true;

  @override
  Future<List<Subscription>> myHistory() async {
    if (failing) throw const AuthFailure(AuthFailureCode.network);
    return history;
  }
}

Subscription _period(String id, String package, DateTime from, DateTime to) =>
    Subscription(id: id, startsAt: from, endsAt: to, packageName: package);

/// Scrolls until [target] can be tapped (not merely built in the cache
/// extent), then lets what scrolling brought into view finish loading:
/// the subscription card starts its history request when it is built.
/// [settle] is off while a request is deliberately held open (its spinner
/// never settles).
Future<void> _scrollTo(
  WidgetTester tester,
  Finder target, {
  bool settle = true,
}) async {
  await tester.scrollUntilVisible(
    target.hitTestable(),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  if (settle) await settleInk(tester);
}

void main() {
  setUpAll(loadInkFonts);

  testWidgets('a renewal read on resume shows in the history too', (
    tester,
  ) async {
    setWindow(tester, phone);
    setLook(tester);
    final now = DateTime.now();
    final ends = now.add(const Duration(days: 3));
    final auth = FakeAuthService()
      ..status = SubscriptionStatus(
        active: true,
        endsAt: ends,
        daysLeft: 3,
        currentPackage: 'شهري',
      )
      ..history = [
        _period('s1', 'شهري', now.subtract(const Duration(days: 27)), ends),
      ];
    await tester.pumpWidget(inkApp(home: const SettingsScreen(), auth: auth));
    await settleInk(tester);
    await _scrollTo(tester, find.text('تسجيل الخروج'));
    expect(find.text('شهري', skipOffstage: false), findsNWidgets(2));
    expect(find.text('سنوي ممتد', skipOffstage: false), findsNothing);

    // The admin activates a package while the app is in the background;
    // coming back reads the standing again (SubscriptionFrame).
    final renewed = ends.add(const Duration(days: 365));
    auth
      ..status = SubscriptionStatus(
        active: true,
        endsAt: renewed,
        daysLeft: 368,
        currentPackage: 'سنوي ممتد',
      )
      ..history = [_period('s2', 'سنوي ممتد', ends, renewed), ...auth.history];
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SettingsScreen)),
    );
    await container.read(sessionProvider.notifier).refreshStatus();
    await settleInk(tester);
    // On the card and as a row of the history.
    expect(find.text('سنوي ممتد', skipOffstage: false), findsNWidgets(2));
  });

  testWidgets('a history that fails to load says so and can be retried', (
    tester,
  ) async {
    setWindow(tester, phone);
    setLook(tester);
    final now = DateTime.now();
    final auth = _HistoryFails()
      ..history = [
        _period(
          's1',
          'باقة الربيع',
          now.subtract(const Duration(days: 10)),
          now.add(const Duration(days: 100)),
        ),
      ];
    await tester.pumpWidget(inkApp(home: const SettingsScreen(), auth: auth));
    await settleInk(tester);
    await _scrollTo(tester, find.text('تسجيل الخروج'));
    expect(
      find.text('تعذّر تحميل سجل الاشتراك', skipOffstage: false),
      findsOneWidget,
    );
    auth.failing = false;
    await tester.tap(find.text('إعادة المحاولة'));
    await settleInk(tester);
    expect(find.text('تعذّر تحميل سجل الاشتراك'), findsNothing);
    expect(find.text('باقة الربيع', skipOffstage: false), findsOneWidget);
  });

  testWidgets('a failed sign-out is said, not dropped', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(home: const SettingsScreen(), auth: _SignOutFails()),
    );
    await settleInk(tester);
    await _scrollTo(tester, find.text('تسجيل الخروج'));
    await tester.tap(find.text('تسجيل الخروج'));
    await settleInk(tester);
    expect(find.textContaining('تعذّر تسجيل الخروج.'), findsOneWidget);
  });

  testWidgets('the clinic profile is read only, with who manages it', (
    tester,
  ) async {
    setWindow(tester, phone);
    setLook(tester);
    final l10n = lookupAppLocalizations(const Locale('ar'));
    await tester.pumpWidget(inkApp(home: const SettingsScreen()));
    await settleInk(tester);

    expect(find.byType(ProfileCard), findsOneWidget);
    expect(find.text('د. لينا مراد'), findsOneWidget);
    expect(find.text('عيادة النخيل للتغذية'), findsOneWidget);
    expect(find.text(l10n.profileManagedByAdmin), findsOneWidget);
    // Nothing to type in, no logo to pick, no save bar.
    expect(find.byType(TextField), findsNothing);
    expect(find.text(l10n.widgetsProfileAddLogo), findsNothing);
    expect(find.text(l10n.widgetsProfileChangeLogo), findsNothing);
    expect(find.text(l10n.actionSave), findsNothing);
    // The address was never set: a dash, read as "not set".
    expect(find.text('—'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        '${l10n.widgetsProfileAddress}, ${l10n.profileNotSet}',
      ),
      findsOneWidget,
    );
    // Theme and language are still the dietitian's to choose.
    expect(find.byType(InkSegmented<ThemeMode>), findsOneWidget);
    await _scrollTo(tester, find.byType(InkSegmented<AppLanguage>));
    expect(find.byType(InkSegmented<AppLanguage>), findsOneWidget);
  });

  testWidgets('a clinic profile that fails to load says so, with a retry', (
    tester,
  ) async {
    setWindow(tester, phone);
    setLook(tester);
    final l10n = lookupAppLocalizations(const Locale('ar'));
    await tester.pumpWidget(
      inkApp(
        home: const SettingsScreen(),
        fakes: const FakeBehaviour(fail: true),
      ),
    );
    await settleInk(tester);
    expect(find.text(l10n.widgetsProfileLoadFailed), findsOneWidget);
    expect(find.text(l10n.actionRetry), findsWidgets);
  });

  group('change password', () {
    final l10n = lookupAppLocalizations(const Locale('ar'));
    final currentField = find.byWidgetPredicate(
      (w) => w is InkField && w.label == l10n.currentPasswordLabel,
    );
    final submit = find.byWidgetPredicate(
      (w) => w is InkButton && w.label == l10n.settingsChangePassword,
    );

    Future<FakeAuthService> open(WidgetTester tester) async {
      setWindow(tester, phone);
      setLook(tester);
      final auth = FakeAuthService();
      await tester.pumpWidget(inkApp(home: const SettingsScreen(), auth: auth));
      await settleInk(tester);
      await _scrollTo(tester, find.text(l10n.settingsChangePassword));
      await tester.tap(find.text(l10n.settingsChangePassword));
      await settleInk(tester);
      expect(currentField, findsOneWidget);
      return auth;
    }

    Future<void> fill(
      WidgetTester tester, {
      required String current,
      required String password,
      required String confirm,
    }) async {
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), current);
      await tester.enterText(fields.at(1), password);
      await tester.enterText(fields.at(2), confirm);
      await tester.pump();
    }

    Future<void> tapSubmit(WidgetTester tester) async {
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await settleInk(tester);
    }

    testWidgets('the new password is checked before anything is sent', (
      tester,
    ) async {
      final auth = await open(tester);

      await fill(tester, current: 'x', password: 'short', confirm: 'short');
      await tapSubmit(tester);
      expect(find.text(l10n.passwordTooShort), findsOneWidget);

      await fill(
        tester,
        current: 'correct-horse-9',
        password: 'a-long-new-pass-9',
        confirm: 'a-long-new-pass-8',
      );
      await tapSubmit(tester);
      expect(find.text(l10n.passwordMismatch), findsOneWidget);

      await fill(
        tester,
        current: 'correct-horse-9',
        password: 'correct-horse-9',
        confirm: 'correct-horse-9',
      );
      await tapSubmit(tester);
      expect(find.text(l10n.settingsPasswordSameAsCurrent), findsOneWidget);

      expect(auth.currentPasswordsSent, isEmpty);
    });

    testWidgets('the current password is sent; a wrong one is said, and the '
        'right one changes the password', (tester) async {
      final auth = await open(tester);

      await fill(
        tester,
        current: 'not-my-password',
        password: 'a-long-new-pass-9',
        confirm: 'a-long-new-pass-9',
      );
      await tapSubmit(tester);
      expect(auth.currentPasswordsSent, ['not-my-password']);
      expect(auth.changedPasswords, isEmpty);
      expect(find.text(l10n.authCurrentPasswordWrong), findsOneWidget);
      // Still open, to try again.
      expect(currentField, findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'correct-horse-9',
      );
      await tester.pump();
      await tapSubmit(tester);
      expect(auth.currentPasswordsSent.last, 'correct-horse-9');
      expect(auth.changedPasswords, ['a-long-new-pass-9']);
      expect(currentField, findsNothing);
      expect(find.text(l10n.settingsPasswordChanged), findsOneWidget);
      expect(auth.signOuts, 0);
    });

    testWidgets('a wrong current password found after the sheet was swiped '
        'away is still said', (tester) async {
      setWindow(tester, phone);
      setLook(tester);
      final auth = _HeldAuth()..hold = Completer<void>();
      await tester.pumpWidget(inkApp(home: const SettingsScreen(), auth: auth));
      await settleInk(tester);
      await _scrollTo(tester, find.text(l10n.settingsChangePassword));
      await tester.tap(find.text(l10n.settingsChangePassword));
      await settleInk(tester);
      await fill(
        tester,
        current: 'not-my-password',
        password: 'a-long-new-pass-9',
        confirm: 'a-long-new-pass-9',
      );
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.fling(
        find.text(l10n.settingsChangePasswordLead),
        const Offset(0, 600),
        3000,
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(currentField, findsNothing);

      auth.hold!.complete();
      await settleInk(tester);
      expect(tester.takeException(), isNull);
      expect(auth.changedPasswords, isEmpty);
      expect(find.text(l10n.authCurrentPasswordWrong), findsOneWidget);
    });
  });
}

/// The fake auth, with a password change that can be held open.
class _HeldAuth extends FakeAuthService {
  Completer<void>? hold;

  @override
  Future<void> changePassword(
    String newPassword, {
    String? currentPassword,
  }) async {
    await hold?.future;
    return await super.changePassword(
      newPassword,
      currentPassword: currentPassword,
    );
  }
}
