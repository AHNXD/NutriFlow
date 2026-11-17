import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:nutri_flow/data/providers/dietitian_profile_providers.dart';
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

void main() {
  setUpAll(loadInkFonts);

  testWidgets('a failed sign-out is said, not dropped', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(home: const SettingsScreen(), auth: _SignOutFails()),
    );
    await settleInk(tester);
    await tester.scrollUntilVisible(
      find.text('تسجيل الخروج'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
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
}
