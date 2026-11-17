import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nutri_flow/data/providers/session_gate_observer.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/services/debug_log.dart';

/// One provider container per signed-in user. When the user changes —
/// sign-in, sign-out, a session the server ended — every provider starts
/// again, so nothing one user loaded is ever shown to the next, and the
/// whole navigation stack is rebuilt from the gate.
class AccountScope extends StatefulWidget {
  const AccountScope({
    required this.auth,
    required this.child,
    super.key,
    this.overrides = const [],
  });

  final AuthService auth;
  final List<Override> overrides;
  final Widget child;

  @override
  State<AccountScope> createState() => _AccountScopeState();
}

class _AccountScopeState extends State<AccountScope> {
  late String? _uid = widget.auth.currentUserId;
  StreamSubscription<String?>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.auth.userIdChanges.listen(
      (id) {
        if (id != _uid && mounted) setState(() => _uid = id);
      },
      // A token refresh that failed (offline) comes as an error event. The
      // session is unchanged: the next data call finds out whether it
      // still holds, and the gate signs out if not.
      onError: (Object e) => debugLog('auth state error: ${e.runtimeType}'),
    );
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ProviderScope(
    key: ValueKey(_uid ?? '-'),
    observers: [SessionGateObserver()],
    overrides: [
      authServiceProvider.overrideWithValue(widget.auth),
      ...widget.overrides,
    ],
    child: widget.child,
  );
}
