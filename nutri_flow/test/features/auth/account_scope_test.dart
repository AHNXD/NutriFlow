import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/features/auth/account_scope.dart';

import '../../support/fake_auth.dart';

/// Supabase reports a token refresh that could not reach the server as an
/// error on the auth stream.
class _ErroringAuth extends FakeAuthService {
  final changes = StreamController<String?>.broadcast();

  @override
  Stream<String?> get userIdChanges => changes.stream;
}

void main() {
  testWidgets('an error on the auth stream keeps the user signed in', (
    tester,
  ) async {
    final auth = _ErroringAuth();
    addTearDown(auth.changes.close);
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
    auth.changes.addError(Exception('refresh failed: offline'));
    await tester.pumpAndSettle();
    // Not an uncaught error, and the same container: nothing reloads.
    expect(builds, 1);
    auth.changes.add(null);
    await tester.pumpAndSettle();
    expect(builds, 2, reason: 'still listening after the error');
  });
}
