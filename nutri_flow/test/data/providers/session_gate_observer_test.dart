import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/data/providers/session_gate_observer.dart';
import 'package:nutri_flow/data/providers/session_providers.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../support/fake_auth.dart';

const _lapsed = SubscriptionStatus(
  active: false,
  adminContact: AdminContact(name: 'م', email: 'a@x.io', phone: '1'),
);

void main() {
  test('data refused while the subscription had lapsed loads again once '
      'the renewed session opens the app', () async {
    final auth = FakeAuthService();
    var expired = false;
    var loads = 0;
    // A keep-alive list provider, as the library lists are.
    final plans = FutureProvider<List<String>>((ref) async {
      loads++;
      if (expired) {
        throw const PostgrestException(
          message: 'subscription expired',
          code: 'subscription_expired',
        );
      }
      return ['plan'];
    });
    final container = ProviderContainer(
      observers: [SessionGateObserver()],
      overrides: [authServiceProvider.overrideWithValue(auth)],
    );
    addTearDown(container.dispose);
    final keepPlans = container.listen(plans, (_, _) {});
    addTearDown(keepPlans.close);
    await container.read(sessionProvider.future);
    expect(await container.read(plans.future), ['plan']);

    // The subscription runs out mid-session: the next load is refused and
    // the gate moves to the expired screen.
    expired = true;
    auth.status = _lapsed;
    container.invalidate(plans);
    await pumpEventQueue();
    expect(container.read(plans).error, isA<PostgrestException>());
    expect(
      destinationFor(container.read(sessionProvider)),
      SessionDestination.subscriptionExpired,
    );

    // The admin renews; "check again" opens the app.
    expired = false;
    auth.status = const SubscriptionStatus(active: true, daysLeft: 30);
    await container.read(sessionProvider.notifier).recheck();
    expect(
      destinationFor(container.read(sessionProvider)),
      SessionDestination.dietitian,
    );
    await pumpEventQueue();
    expect(container.read(plans).hasError, isFalse);
    expect(container.read(plans).value, ['plan']);
    expect(loads, 3);
  });

  test(
    'a recheck that keeps the app closed does not reload anything',
    () async {
      final auth = FakeAuthService()..status = _lapsed;
      var loads = 0;
      final plans = FutureProvider<int>((ref) async {
        loads++;
        throw const PostgrestException(
          message: 'subscription expired',
          code: 'subscription_expired',
        );
      });
      final container = ProviderContainer(
        observers: [SessionGateObserver()],
        overrides: [authServiceProvider.overrideWithValue(auth)],
      );
      addTearDown(container.dispose);
      final keepPlans = container.listen(plans, (_, _) {});
      addTearDown(keepPlans.close);
      await pumpEventQueue();
      expect(container.read(plans).hasError, isTrue);
      await container.read(sessionProvider.notifier).recheck();
      await pumpEventQueue();
      expect(
        destinationFor(container.read(sessionProvider)),
        SessionDestination.subscriptionExpired,
      );
      expect(loads, 1);
    },
  );

  group('a write refused outside a provider looks at the session again', () {
    Future<ProviderContainer> signedIn(FakeAuthService auth) async {
      final container = ProviderContainer(
        overrides: [authServiceProvider.overrideWithValue(auth)],
      );
      addTearDown(container.dispose);
      await container.read(sessionProvider.future);
      expect(
        destinationFor(container.read(sessionProvider)),
        SessionDestination.dietitian,
      );
      return container;
    }

    test('Storage refusing an upload under its RLS policy', () async {
      final auth = FakeAuthService();
      final container = await signedIn(auth);
      // The subscription ran out: Storage's write policy
      // (is_active_dietitian) refuses the photo, with no gate code.
      auth.status = _lapsed;
      recheckOnGateError(
        container,
        const StorageException(
          'new row violates row-level security policy',
          error: 'Unauthorized',
          statusCode: '403',
        ),
      );
      await pumpEventQueue();
      expect(
        destinationFor(container.read(sessionProvider)),
        SessionDestination.subscriptionExpired,
      );
    });

    test('other Storage failures leave the session alone', () async {
      final auth = FakeAuthService();
      final container = await signedIn(auth);
      final checks = auth.statusChecks;
      recheckOnGateError(
        container,
        const StorageException('Payload too large', statusCode: '413'),
      );
      await pumpEventQueue();
      expect(auth.statusChecks, checks);
    });

    Future<ProviderContainer> pumpTap(
      WidgetTester tester,
      FakeAuthService auth,
      void Function(BuildContext context) onTap,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [authServiceProvider.overrideWithValue(auth)],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => onTap(context),
                  child: const Text('go'),
                ),
              ),
            ),
          ),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.text('go')),
      );
      await tester.runAsync(() => container.read(sessionProvider.future));
      return container;
    }

    const refused = PostgrestException(
      message: 'subscription expired',
      code: 'subscription_expired',
    );

    testWidgets('a drag or menu action started with launchInk', (tester) async {
      final auth = FakeAuthService();
      final container = await pumpTap(
        tester,
        auth,
        (context) => launchInk(context, () async => throw refused),
      );
      auth.status = _lapsed;
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(
        destinationFor(container.read(sessionProvider)),
        SessionDestination.subscriptionExpired,
      );
    });

    testWidgets('an Undo whose restore is refused', (tester) async {
      final auth = FakeAuthService();
      final container = await pumpTap(
        tester,
        auth,
        (context) => unawaited(
          runInk(
            context,
            () async {},
            success: 'حُذف.',
            failure: 'تعذّر الحذف.',
            onUndo: () async => throw refused,
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      auth.status = _lapsed;
      await tester.tap(find.text('تراجع'));
      await tester.pumpAndSettle();
      expect(
        destinationFor(container.read(sessionProvider)),
        SessionDestination.subscriptionExpired,
      );
    });
  });
}
