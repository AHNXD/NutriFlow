import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/models/subscription.dart';
import 'package:nutri_flow/providers/gate_errors.dart';
import 'package:nutri_flow/ui_v2/ink_app.dart';
import 'package:nutri_flow/ui_v2/screens/admin/admin_shell.dart';
import 'package:nutri_flow/ui_v2/screens/admin/dietitians_screen.dart';
import 'package:nutri_flow/ui_v2/screens/admin/packages_screen.dart';
import 'package:nutri_flow/ui_v2/screens/admin/shared_foods_screen.dart';
import 'package:nutri_flow/ui_v2/screens/settings/settings_screen.dart';
import 'package:nutri_flow/ui_v2/session/session_gate.dart';
import 'package:nutri_flow/ui_v2/session/subscription_expired_screen.dart';
import 'package:nutri_flow/ui_v2/shell/ink_shell.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/ink_harness.dart';

Future<FakeAdminService> pumpAdmin(
  WidgetTester tester, {
  Size size = phone,
  AdminTab tab = AdminTab.overview,
}) async {
  setWindow(tester, size);
  final admin = FakeAdminService();
  await tester.pumpWidget(
    inkApp(
      home: AdminShell(initial: tab),
      auth: FakeAuthService(account: sampleAdmin),
      admin: admin,
    ),
  );
  await settleInk(tester);
  return admin;
}

Future<void> typeInto(WidgetTester tester, String label, String text) async {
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

void main() {
  setUpAll(loadInkFonts);

  group('admin area', () {
    testWidgets('overview counts; a figure opens the filtered list', (
      tester,
    ) async {
      final admin = await pumpAdmin(tester);
      expect(find.text('اشتراك فعّال'), findsOneWidget);
      expect(find.text('2'), findsOneWidget); // active + expiring
      await tester.tap(find.text('ينتهي خلال 7 أيام'));
      await settleInk(tester);
      expect(find.byType(DietitiansScreen), findsOneWidget);
      expect(admin.calls.last, 'list::expiring');
      expect(find.text('د. عمر حداد'), findsOneWidget);
      expect(find.text('د. لينا مراد'), findsNothing);
    });

    testWidgets('phone: the detail opens as a page', (tester) async {
      await pumpAdmin(tester, tab: AdminTab.dietitians);
      expect(find.byType(DietitianDetail), findsNothing);
      await tester.tap(find.text('د. لينا مراد'));
      await settleInk(tester);
      expect(find.byType(DietitianDetail), findsOneWidget); // pushed page
    });

    testWidgets('wide: side rail and two panes', (tester) async {
      await pumpAdmin(
        tester,
        size: const Size(1280, 860),
        tab: AdminTab.dietitians,
      );
      expect(find.text('اختر أخصائيًا لعرض حسابه واشتراكاته.'), findsOneWidget);
      await tester.tap(find.text('د. لينا مراد'));
      await settleInk(tester);
      expect(find.byType(DietitianDetail), findsOneWidget);
      expect(find.byType(DietitiansScreen), findsOneWidget); // same screen
    });

    testWidgets('new dietitian: the temporary password is shown once', (
      tester,
    ) async {
      final admin = await pumpAdmin(tester, tab: AdminTab.dietitians);
      await tester.tap(find.text('جديد'));
      await settleInk(tester);
      await typeInto(tester, 'الاسم الكامل', 'هالة');
      await typeInto(tester, 'البريد الإلكتروني', 'not-an-email');
      await tester.tap(find.text('إنشاء الحساب'));
      await settleInk(tester);
      expect(find.text('اكتب بريدًا إلكترونيًا صحيحًا.'), findsOneWidget);
      expect(admin.calls.where((c) => c.startsWith('create')), isEmpty);

      await typeInto(tester, 'البريد الإلكتروني', 'hala@clinic.io');
      await tester.tap(find.text('إنشاء الحساب'));
      await settleInk(tester);
      expect(admin.calls, contains('create:hala@clinic.io'));
      expect(find.text('Tmp7kQx9vWm2Pz'), findsOneWidget);
      String? clipboard;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard = (call.arguments as Map)['text'] as String?;
          }
          if (call.method == 'Clipboard.getData') return {'text': clipboard};
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await tester.tap(find.text('نسخ'));
      await settleInk(tester);
      expect(find.text('نُسخت'), findsOneWidget);
      expect(clipboard, 'Tmp7kQx9vWm2Pz');
      await tester.tap(find.text('تم، سلّمتها'));
      await settleInk(tester);
      expect(find.text('Tmp7kQx9vWm2Pz'), findsNothing);
      // The copy is cleared after a minute, even with the sheet closed.
      await tester.pump(const Duration(minutes: 1));
      await tester.pump();
      expect(clipboard, '');
    });

    testWidgets('a taken email is said in the form', (tester) async {
      final admin = await pumpAdmin(tester, tab: AdminTab.dietitians);
      admin.failCreateWithTaken = true;
      await tester.tap(find.text('جديد'));
      await settleInk(tester);
      await typeInto(tester, 'الاسم الكامل', 'هالة');
      await typeInto(tester, 'البريد الإلكتروني', 'lina@clinic.io');
      await tester.tap(find.text('إنشاء الحساب'));
      await settleInk(tester);
      expect(find.text('هذا البريد مسجّل لحساب آخر.'), findsOneWidget);
    });

    testWidgets('renew from the current end; disable needs confirming', (
      tester,
    ) async {
      final admin = await pumpAdmin(
        tester,
        size: const Size(1280, 860),
        tab: AdminTab.dietitians,
      );
      await tester.tap(find.text('د. عمر حداد'));
      await settleInk(tester);
      await tester.tap(find.text('تجديد'));
      await settleInk(tester);
      expect(
        find.textContaining('يمتد من نهاية الاشتراك الحالي'),
        findsOneWidget,
      );
      expect(
        find.text('قديم'),
        findsNothing,
        reason: 'inactive packages are not offered',
      );
      await tester.tap(find.text('سنوي'));
      await settleInk(tester);
      await tester.tap(find.textContaining('تفعيل حتى'));
      await settleInk(tester);
      expect(admin.calls, contains('activate:d2:p2'));

      await tester.tap(find.text('إيقاف الحساب'));
      await settleInk(tester);
      expect(
        find.textContaining('يُسجَّل خروجه من كل الأجهزة'),
        findsOneWidget,
      );
      await tester.tap(find.text('إلغاء'));
      await settleInk(tester);
      expect(admin.calls.where((c) => c.startsWith('disable')), isEmpty);
      await tester.tap(find.text('إيقاف الحساب'));
      await settleInk(tester);
      await tester.tap(find.text('إيقاف الحساب').last);
      await settleInk(tester);
      expect(admin.calls, contains('disable:d2'));
    });

    testWidgets('reset password shows the new temporary password', (
      tester,
    ) async {
      final admin = await pumpAdmin(
        tester,
        size: const Size(1280, 860),
        tab: AdminTab.dietitians,
      );
      await tester.tap(find.text('سارة خوري'));
      await settleInk(tester);
      expect(find.text('لم يغيّر كلمة المرور المؤقتة بعد.'), findsOneWidget);
      await tester.tap(find.text('إعادة تعيين كلمة المرور'));
      await settleInk(tester);
      await tester.tap(find.text('إعادة التعيين'));
      await settleInk(tester);
      expect(admin.calls, contains('reset:d4'));
      expect(find.text('Nw4rTmpPass8x'), findsOneWidget);
    });

    testWidgets('packages: validated; a used one cannot be deleted', (
      tester,
    ) async {
      final admin = await pumpAdmin(tester, tab: AdminTab.packages);
      expect(find.byType(PackagesScreen), findsOneWidget);
      await tester.tap(find.text('باقة جديدة'));
      await settleInk(tester);
      await typeInto(tester, 'الاسم', 'ربع سنوي');
      await typeInto(tester, 'المدة', '0');
      await tester.tap(find.text('إنشاء الباقة'));
      await settleInk(tester);
      expect(find.text('اكتب عدد أيام بين 1 و3660.'), findsOneWidget);
      await typeInto(tester, 'المدة', '90');
      await tester.tap(find.text('إنشاء الباقة'));
      await settleInk(tester);
      expect(admin.calls, contains('save:ربع سنوي:90:true'));

      await tester.tap(find.text('شهري'));
      await settleInk(tester);
      await tester.tap(find.text('حذف'));
      await settleInk(tester);
      await tester.tap(find.text('حذف الباقة'));
      await settleInk(tester);
      expect(find.textContaining('استُخدمت في اشتراكات'), findsOneWidget);
      expect(admin.packageRows.any((p) => p.id == 'p1'), isTrue);
    });

    testWidgets('shared foods: hide with undo, delete after confirming', (
      tester,
    ) async {
      final admin = await pumpAdmin(tester, tab: AdminTab.foods);
      expect(find.byType(SharedFoodsScreen), findsOneWidget);
      await tester.tap(find.byTooltip('إخفاء').first);
      await settleInk(tester);
      expect(admin.calls, contains('hide:f1'));
      expect(find.text('مسؤول النظام · مخفي'), findsOneWidget);
      await tester.tap(find.text('تراجع'));
      await settleInk(tester);
      expect(admin.calls, contains('show:f1'));

      await tester.tap(find.byTooltip('حذف').last);
      await settleInk(tester);
      await tester.tap(find.text('حذف الصنف'));
      await settleInk(tester);
      expect(admin.calls, contains('delete-food:f2'));
      expect(find.text('لبنة'), findsNothing);
    });
  });

  group('dietitian subscription', () {
    Future<FakeAuthService> pumpApp(
      WidgetTester tester,
      SubscriptionStatus status,
    ) async {
      setWindow(tester, phone);
      final auth = FakeAuthService()..status = status;
      await tester.pumpWidget(
        inkApp(
          home: const InkEntrance(),
          auth: auth,
          observers: [SessionGateObserver()],
        ),
      );
      await settleInk(tester);
      return auth;
    }

    testWidgets('the last seven days show a banner over the app', (
      tester,
    ) async {
      await pumpApp(
        tester,
        const SubscriptionStatus(
          active: true,
          daysLeft: 3,
          adminContact: AdminContact(name: 'مسؤول النظام'),
        ),
      );
      expect(find.byType(InkShell), findsOneWidget);
      expect(find.byType(SubscriptionBanner), findsOneWidget);
      expect(
        find.text('ينتهي اشتراكك بعد 3 أيام. جدّده مع مسؤول النظام.'),
        findsOneWidget,
      );
    });

    testWidgets('no banner with time to spare', (tester) async {
      await pumpApp(
        tester,
        const SubscriptionStatus(active: true, daysLeft: 30),
      );
      expect(find.byType(SubscriptionFrame), findsOneWidget);
      expect(find.textContaining('ينتهي اشتراكك'), findsNothing);
    });

    testWidgets(
      'expired: a full screen with the admin contact; renewal opens the app',
      (tester) async {
        final auth = await pumpApp(
          tester,
          SubscriptionStatus(
            active: false,
            endsAt: DateTime(2026, 11, 1),
            adminContact: const AdminContact(
              name: 'مسؤول النظام',
              phone: '+961 1 234 567',
              email: 'admin@clinic.io',
            ),
          ),
        );
        expect(find.byType(SubscriptionExpiredScreen), findsOneWidget);
        expect(find.byType(InkShell), findsNothing);
        expect(
          find.text(
            'انتهى في 1 نوفمبر 2026. جدّده مع مسؤول النظام لتتابع العمل.',
          ),
          findsOneWidget,
        );
        expect(find.text('مسؤول النظام'), findsOneWidget);
        expect(find.textContaining('+961 1 234 567'), findsOneWidget);

        auth.status = const SubscriptionStatus(active: true, daysLeft: 30);
        await tester.tap(find.text('تحقّق مجددًا'));
        await settleInk(tester);
        expect(find.byType(InkShell), findsOneWidget);
      },
    );

    testWidgets('a subscription that ends mid-session moves the app', (
      tester,
    ) async {
      final auth = await pumpApp(
        tester,
        const SubscriptionStatus(active: true, daysLeft: 30),
      );
      auth.status = const SubscriptionStatus(active: false);
      final container = ProviderScopeFinder.of(tester);
      recheckOnGateError(
        container,
        const PostgrestException(message: '{}', code: 'subscription_expired'),
      );
      await settleInk(tester);
      expect(find.byType(SubscriptionExpiredScreen), findsOneWidget);
    });

    testWidgets('settings shows the subscription', (tester) async {
      setWindow(tester, phone);
      final auth = FakeAuthService()
        ..status = SubscriptionStatus(
          active: true,
          daysLeft: 120,
          currentPackage: 'سنوي',
          endsAt: DateTime(2027, 3, 14),
        )
        ..history = [
          Subscription(
            id: 's',
            startsAt: DateTime(2026, 3, 14),
            endsAt: DateTime(2027, 3, 14),
            packageName: 'سنوي',
          ),
        ];
      await tester.pumpWidget(inkApp(home: const SettingsScreen(), auth: auth));
      await settleInk(tester);
      await tester.scrollUntilVisible(
        find.text('فعّال حتى 14 مارس 2027'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('بقي 120 يومًا'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('14 مارس 2026 – 14 مارس 2027'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('14 مارس 2026 – 14 مارس 2027'), findsOneWidget);
    });
  });

  test('gate codes are recognised', () {
    expect(
      gateCodeOf(
        const PostgrestException(message: 'x', code: 'subscription_expired'),
      ),
      'subscription_expired',
    );
    expect(
      gateCodeOf(const PostgrestException(message: 'x', code: '42501')),
      isNull,
    );
    expect(gateCodeOf(StateError('x')), isNull);
  });
}

/// The test app's provider container.
abstract final class ProviderScopeFinder {
  static ProviderContainer of(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
}
