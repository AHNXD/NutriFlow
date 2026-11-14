import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/account.dart';
import '../services/auth_service.dart';

/// The session, resolved once per signed-in user.
sealed class SessionState {
  const SessionState();
}

final class SignedOut extends SessionState {
  const SignedOut({this.reason});
  final SignOutReason? reason;
}

final class SignedIn extends SessionState {
  const SignedIn(this.account);
  final Account account;
}

/// Where the app may be, given the session. The one place that decides
/// which part of the app is reachable: nothing but sign-in without a
/// session, nothing but the password change until it is done, and each
/// role only its own area.
enum SessionDestination {
  loading,
  error,
  signIn,
  changePassword,
  admin,
  dietitian,
}

SessionDestination destinationFor(AsyncValue<SessionState> session) =>
    switch (session) {
      AsyncData(value: SignedOut()) => SessionDestination.signIn,
      AsyncData(value: SignedIn(:final account))
          when account.mustChangePassword =>
        SessionDestination.changePassword,
      AsyncData(value: SignedIn(:final account)) when account.isAdmin =>
        SessionDestination.admin,
      AsyncData(value: SignedIn()) => SessionDestination.dietitian,
      AsyncError() => SessionDestination.error,
      _ => SessionDestination.loading,
    };

final sessionProvider = AsyncNotifierProvider<SessionNotifier, SessionState>(
  SessionNotifier.new,
);

/// The signed-in account, for screens inside a signed-in area.
final currentAccountProvider = Provider<Account?>((ref) {
  final s = ref.watch(sessionProvider).valueOrNull;
  return s is SignedIn ? s.account : null;
});

class SessionNotifier extends AsyncNotifier<SessionState> {
  bool _disposed = false;

  AuthService get _auth => ref.read(authServiceProvider);

  @override
  Future<SessionState> build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    return _resolve();
  }

  Future<SessionState> _resolve() async {
    final auth = _auth;
    if (auth.currentUserId == null) {
      return SignedOut(reason: auth.takeSignOutReason());
    }
    try {
      final account = await auth.fetchAccount();
      if (account.disabled) {
        return await _signOutFor(SignOutReason.accountDisabled);
      }
      return SignedIn(account);
    } on AuthFailure catch (f) {
      return switch (f.code) {
        AuthFailureCode.accountDisabled => _signOutFor(
          SignOutReason.accountDisabled,
        ),
        AuthFailureCode.noAccount => _signOutFor(SignOutReason.noAccount),
        AuthFailureCode.sessionExpired => _signOutFor(
          SignOutReason.sessionExpired,
        ),
        // Network and the rest: stay signed in, show retry.
        _ => throw f,
      };
    }
  }

  Future<SessionState> _signOutFor(SignOutReason reason) async {
    await _auth.signOut(reason: reason);
    return SignedOut(reason: _auth.takeSignOutReason() ?? reason);
  }

  void _set(AsyncValue<SessionState> value) {
    if (!_disposed) state = value;
  }

  /// Throws [AuthFailure]; on success the session moves on by itself.
  Future<void> signIn(String email, String password) async {
    await _auth.signIn(email: email, password: password);
    _set(await AsyncValue.guard(_resolve));
  }

  /// Throws [AuthFailure].
  Future<void> changePassword(String newPassword) async {
    await _auth.changePassword(newPassword);
    _set(await AsyncValue.guard(_resolve));
  }

  Future<void> retry() async {
    _set(const AsyncLoading());
    _set(await AsyncValue.guard(_resolve));
  }

  Future<void> signOut() async {
    await _auth.signOut();
    _set(const AsyncData(SignedOut()));
  }

  /// A data call was refused by the request gate (disabled account,
  /// password change pending): look again, without leaving the screen
  /// unless the answer changed.
  Future<void> recheck() async => _set(await AsyncValue.guard(_resolve));
}

/// Password rules, the same as the backend's (app/routers/account.py).
enum PasswordProblem { tooShort, tooLong, tooSimple }

PasswordProblem? passwordProblem(String pw) {
  if (pw.length < 10) return PasswordProblem.tooShort;
  if (_utf8Length(pw) > 72) return PasswordProblem.tooLong;
  if (RegExp(r'^\d+$').hasMatch(pw) || pw.split('').toSet().length < 5) {
    return PasswordProblem.tooSimple;
  }
  return null;
}

int _utf8Length(String s) {
  var n = 0;
  for (final r in s.runes) {
    n += r < 0x80
        ? 1
        : r < 0x800
        ? 2
        : r < 0x10000
        ? 3
        : 4;
  }
  return n;
}
