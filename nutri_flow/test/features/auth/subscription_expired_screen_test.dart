import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/app.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/features/auth/subscription_expired_screen.dart';

import '../../support/app_harness.dart';

const _launcher = MethodChannel('plugins.flutter.io/url_launcher');

/// Answers url_launcher's calls with [answer] and records the URLs.
List<String> _mockLauncher(Future<Object?> Function() answer) {
  final launched = <String>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        ..setMockMethodCallHandler(_launcher, (call) {
          if (call.method == 'launch') {
            final args = call.arguments as Map<Object?, Object?>;
            launched.add(args['url'].toString());
          }
          return answer();
        });
  addTearDown(() => messenger.setMockMethodCallHandler(_launcher, null));
  return launched;
}

Future<void> _pumpExpired(WidgetTester tester) async {
  setWindow(tester, phone);
  final auth = FakeAuthService()
    ..status = const SubscriptionStatus(
      active: false,
      adminContact: AdminContact(
        name: 'مسؤول النظام',
        email: 'admin@clinic.io',
        phone: '+961 1 234 567',
      ),
    );
  await tester.pumpWidget(inkApp(home: const AppEntrance(), auth: auth));
  await settleInk(tester);
  expect(find.byType(SubscriptionExpiredScreen), findsOneWidget);
}

void main() {
  setUpAll(loadInkFonts);

  testWidgets('the admin phone opens the dialer', (tester) async {
    final launched = _mockLauncher(() async => true);
    await _pumpExpired(tester);
    await tester.tap(find.text('اتصال'));
    await settleInk(tester);
    expect(launched, ['tel:+9611234567']);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('no dialer on the device: says so, with the number', (
    tester,
  ) async {
    _mockLauncher(() async => false);
    await _pumpExpired(tester);
    await tester.tap(find.text('اتصال'));
    await settleInk(tester);
    expect(find.textContaining('تعذّر فتح تطبيق الهاتف'), findsOneWidget);
  });

  testWidgets('a launcher that fails: says so instead of an uncaught error', (
    tester,
  ) async {
    _mockLauncher(() async => throw PlatformException(code: 'ACTIVITY'));
    await _pumpExpired(tester);
    await tester.tap(find.text('بريد إلكتروني'));
    await settleInk(tester);
    expect(find.textContaining('تعذّر فتح تطبيق البريد'), findsOneWidget);
  });
}
