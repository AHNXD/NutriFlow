import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/data/providers/dietitian_profile_providers.dart';
import 'package:nutri_flow/data/providers/session_providers.dart';
import 'package:nutri_flow/features/settings/settings_screen.dart';
import 'package:nutri_flow/services/auth_service.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart';

/// Sign-out that cannot reach the device's session store.
class _SignOutFails extends FakeAuthService {
  @override
  Future<void> signOut({SignOutReason? reason}) async =>
      throw Exception('secure storage unavailable');
}

/// A profile save that waits until the test lets it finish.
class _HeldSave extends FakeProfileRepository {
  _HeldSave() : super(const FakeBehaviour());

  final release = Completer<void>();

  @override
  Future<DietitianProfile> saveContact(DietitianProfile profile) async {
    await release.future;
    return await super.saveContact(profile);
  }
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

  testWidgets('an edit made while saving keeps the form dirty', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    final repo = _HeldSave();
    await tester.pumpWidget(
      inkApp(
        home: const SettingsScreen(),
        overrides: [dietitianProfileRepositoryProvider.overrideWithValue(repo)],
      ),
    );
    await settleInk(tester);
    final name = find.byType(TextField).first;
    await tester.enterText(name, 'عيادة النخيل');
    await settleInk(tester);
    await tester.tap(find.text('حفظ التغييرات'));
    await tester.pump();
    // The save is in flight; a further edit is not part of it.
    await tester.enterText(name, 'عيادة النخيل للتغذية');
    await tester.pump();
    repo.release.complete();
    await settleInk(tester);
    expect(find.text('حفظ التغييرات'), findsOneWidget);
    expect(find.text('لا تغييرات'), findsNothing);
  });

  testWidgets('signing out with unsaved clinic edits asks first', (
    tester,
  ) async {
    setWindow(tester, phone);
    setLook(tester);
    final auth = FakeAuthService();
    await tester.pumpWidget(inkApp(home: const SettingsScreen(), auth: auth));
    await settleInk(tester);
    await tester.enterText(find.byType(TextField).first, 'عيادة النخيل');
    await settleInk(tester);
    await _scrollTo(tester, find.text('تسجيل الخروج'), settle: false);
    await tester.tap(find.text('تسجيل الخروج'));
    await settleInk(tester);
    expect(find.text('تغييرات غير محفوظة'), findsOneWidget);

    // Kept: the edits stay, nothing is signed out.
    await tester.tap(find.text('إلغاء'));
    await settleInk(tester);
    expect(auth.signOuts, 0);
    expect(find.text('حفظ التغييرات'), findsOneWidget);

    // The closed sheet gives focus back to the edited field, above.
    await _scrollTo(tester, find.text('تسجيل الخروج'), settle: false);
    await tester.tap(find.text('تسجيل الخروج'));
    await settleInk(tester);
    await tester.tap(find.text('تسجيل الخروج دون حفظ'));
    await settleInk(tester);
    expect(auth.signOuts, 1);
  });

  testWidgets('signing out waits for a clinic save in flight', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    final auth = FakeAuthService();
    final repo = _HeldSave();
    await tester.pumpWidget(
      inkApp(
        home: const SettingsScreen(),
        auth: auth,
        overrides: [dietitianProfileRepositoryProvider.overrideWithValue(repo)],
      ),
    );
    await settleInk(tester);
    await tester.enterText(find.byType(TextField).first, 'عيادة النخيل');
    await settleInk(tester);
    await tester.tap(find.text('حفظ التغييرات'));
    await tester.pump();
    await _scrollTo(tester, find.text('تسجيل الخروج'), settle: false);
    await tester.tap(find.text('تسجيل الخروج'));
    await tester.pump();
    // A sign-out now would dispose the account's providers under the save
    // and drop its contact details.
    expect(auth.signOuts, 0);
    repo.release.complete();
    await settleInk(tester);
    expect(repo.saved.last.name, 'عيادة النخيل');
    await tester.tap(find.text('تسجيل الخروج'));
    await settleInk(tester);
    expect(auth.signOuts, 1);
  });
}
