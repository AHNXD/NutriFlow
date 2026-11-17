import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/data/providers/session_gate_observer.dart';
import 'package:nutri_flow/data/providers/session_providers.dart';
import 'package:nutri_flow/services/auth_service.dart';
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
}
