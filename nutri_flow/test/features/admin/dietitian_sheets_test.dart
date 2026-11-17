import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/features/admin/admin_shell.dart';
import 'package:nutri_flow/features/admin/dietitians_screen.dart';
import 'package:nutri_flow/services/admin_service.dart';

import '../../support/app_harness.dart';

/// The fake admin, with calls that can be held open and failures to say.
class _HeldAdmin extends FakeAdminService {
  Completer<void>? hold;
  AdminFailureCode? failActivate;

  /// Activation moves the dietitian to "active", out of a filtered list.
  bool activateChangesStanding = false;
  int packageLoads = 0;

  @override
  Future<NewAccount> createDietitian({
    required String email,
    required String fullName,
    String? phone,
  }) async {
    await hold?.future;
    return await super.createDietitian(
      email: email,
      fullName: fullName,
      phone: phone,
    );
  }

  @override
  Future<List<Package>> packages() {
    packageLoads++;
    return super.packages();
  }

  @override
  Future<Subscription> activate(String dietitianId, String packageId) async {
    await hold?.future;
    if (failActivate case final code?) throw AdminFailure(code);
    final s = await super.activate(dietitianId, packageId);
    if (activateChangesStanding) {
      final i = dietitianRows.indexWhere((d) => d.id == dietitianId);
      final d = dietitianRows[i];
      dietitianRows[i] = DietitianSummary(
        id: d.id,
        email: d.email,
        fullName: d.fullName,
        endsAt: s.endsAt,
        daysLeft: 365,
        standing: Standing.active,
      );
    }
    return s;
  }
}

Future<_HeldAdmin> _pump(
  WidgetTester tester, {
  Size size = phone,
  _HeldAdmin? admin,
}) async {
  setWindow(tester, size);
  final a = admin ?? _HeldAdmin();
  await tester.pumpWidget(
    inkApp(
      home: const AdminShell(initial: AdminTab.dietitians),
      auth: FakeAuthService(account: sampleAdmin),
      admin: a,
    ),
  );
  await settleInk(tester);
  return a;
}

Future<void> _typeInto(WidgetTester tester, String label, String text) async {
  final field = find.descendant(
    of: find
        .ancestor(
          of: find.textContaining(label, findRichText: true),
          matching: find.byType(Column),
        )
        .first,
    matching: find.byType(TextFormField),
  );
  await tester.enterText(field, text);
  await tester.pump();
}

/// A few frames, for when a busy spinner keeps pumpAndSettle from ending.
Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// A swipe down on a sheet, by its title.
Future<void> _swipeDown(WidgetTester tester, String title) async {
  await tester.fling(find.text(title), const Offset(0, 600), 3000);
  await _frames(tester);
}

Future<void> _openNewForm(WidgetTester tester) async {
  await tester.tap(find.text('جديد'));
  await settleInk(tester);
  await _typeInto(tester, 'الاسم الكامل', 'هالة');
  await _typeInto(tester, 'البريد الإلكتروني', 'hala@clinic.io');
}

void main() {
  setUpAll(loadInkFonts);

  testWidgets('a swipe down does not close the temporary password', (
    tester,
  ) async {
    await _pump(tester);
    await _openNewForm(tester);
    await tester.tap(find.text('إنشاء الحساب'));
    await settleInk(tester);
    expect(find.text('Tmp7kQx9vWm2Pz'), findsOneWidget);

    await _swipeDown(tester, 'كلمة المرور المؤقتة');
    await settleInk(tester);
    expect(find.text('Tmp7kQx9vWm2Pz'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20)); // the barrier
    await settleInk(tester);
    expect(find.text('Tmp7kQx9vWm2Pz'), findsOneWidget);
  });

  testWidgets('a create sheet swiped away mid-call still shows the password', (
    tester,
  ) async {
    final admin = await _pump(tester);
    admin.hold = Completer<void>();
    await _openNewForm(tester);
    await tester.tap(find.text('إنشاء الحساب'));
    await _frames(tester);
    await _swipeDown(tester, 'أخصائي جديد');
    expect(find.text('أخصائي جديد'), findsNothing);

    admin.hold!.complete();
    await settleInk(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Tmp7kQx9vWm2Pz'), findsOneWidget);
    await tester.tap(find.text('تم، سلّمتها'));
    await settleInk(tester);
    expect(find.text('هالة'), findsOneWidget, reason: 'the list reloaded');
  });

  testWidgets('an activate sheet swiped away mid-call leaves the page open', (
    tester,
  ) async {
    final admin = await _pump(tester);
    await tester.tap(find.text('د. عمر حداد'));
    await settleInk(tester);
    expect(find.byType(DietitianDetailPage), findsOneWidget);
    await tester.tap(find.text('تجديد'));
    await settleInk(tester);
    await tester.tap(find.text('سنوي').last);
    await settleInk(tester);
    admin.hold = Completer<void>();
    await tester.tap(find.textContaining('تفعيل حتى'));
    await _frames(tester);
    await _swipeDown(tester, 'تجديد الاشتراك');
    expect(find.text('تجديد الاشتراك'), findsNothing);

    admin.hold!.complete();
    await settleInk(tester);
    expect(tester.takeException(), isNull);
    expect(admin.calls, contains('activate:d2:p2'));
    expect(find.byType(DietitianDetailPage), findsOneWidget);
    expect(find.textContaining('فُعّل اشتراك د. عمر حداد حتى'), findsOneWidget);
  });

  for (final (name, size) in [
    ('compact', phone),
    ('two panes', const Size(1280, 860)),
  ]) {
    testWidgets(
      '$name: activating someone out of the filter keeps the detail',
      (tester) async {
        final admin = await _pump(tester, size: size)
          ..activateChangesStanding = true;
        await tester.tap(find.text('منتهٍ'));
        await settleInk(tester);
        await tester.tap(find.text('رنا سليمان'));
        await settleInk(tester);
        await tester.tap(find.text('تفعيل اشتراك'));
        await settleInk(tester);
        await tester.tap(find.text('شهري').last);
        await settleInk(tester);
        await tester.tap(find.textContaining('تفعيل حتى'));
        await settleInk(tester);
        expect(admin.calls, contains('activate:d3:p1'));
        expect(find.byType(DietitianDetail), findsOneWidget);
        expect(find.text('الحساب غير موجود.'), findsNothing);
        expect(find.text('رنا سليمان'), findsWidgets);
        expect(find.textContaining('فُعّل حتى'), findsOneWidget);
        expect(find.text('تجديد'), findsOneWidget, reason: 'now active');
      },
    );
  }

  testWidgets('a renewal whose current end has passed starts today', (
    tester,
  ) async {
    final admin = _HeldAdmin();
    // The list was loaded while they were still "expiring"; that end has
    // passed since.
    final i = admin.dietitianRows.indexWhere((d) => d.id == 'd2');
    final d = admin.dietitianRows[i];
    admin.dietitianRows[i] = DietitianSummary(
      id: d.id,
      email: d.email,
      fullName: d.fullName,
      endsAt: DateTime.now().subtract(const Duration(hours: 1)),
      standing: Standing.expiring,
    );
    await _pump(tester, size: const Size(1280, 860), admin: admin);
    await tester.tap(find.text('د. عمر حداد'));
    await settleInk(tester);
    await tester.tap(find.text('تجديد'));
    await settleInk(tester);
    expect(find.textContaining('يمتد من نهاية الاشتراك الحالي'), findsNothing);
    expect(find.text('يبدأ اليوم.'), findsOneWidget);
  });

  testWidgets(
    'a package deactivated elsewhere is named, and the list reloads',
    (tester) async {
      final admin = await _pump(tester, size: const Size(1280, 860))
        ..failActivate = AdminFailureCode.packageInactive;
      await tester.tap(find.text('د. عمر حداد'));
      await settleInk(tester);
      await tester.tap(find.text('تجديد'));
      await settleInk(tester);
      final loads = admin.packageLoads;
      await tester.tap(find.text('سنوي').last);
      await settleInk(tester);
      await tester.tap(find.textContaining('تفعيل حتى'));
      await settleInk(tester);
      expect(
        find.text('هذه الباقة لم تعد فعّالة. اختر باقة أخرى.'),
        findsOneWidget,
      );
      expect(admin.packageLoads, greaterThan(loads));
    },
  );

  testWidgets('a phone the server would refuse is said on the field', (
    tester,
  ) async {
    final admin = await _pump(tester);
    await _openNewForm(tester);
    for (final bad in ['0791234567/0781234567', '079 ext 12', '++']) {
      await _typeInto(tester, 'الهاتف', bad);
      await tester.tap(find.text('إنشاء الحساب'));
      await settleInk(tester);
      expect(find.text('اكتب رقم هاتف صحيحًا.'), findsOneWidget, reason: bad);
    }
    expect(admin.calls.where((c) => c.startsWith('create')), isEmpty);
    await _typeInto(tester, 'الهاتف', '+962 (79) ١٢٣-٤٥٦٧');
    await tester.tap(find.text('إنشاء الحساب'));
    await settleInk(tester);
    expect(admin.calls, contains('create:hala@clinic.io'));
  });
}
