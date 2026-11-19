import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nutri_flow/core/models/account.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/services/pdf_share_service.dart';

/// The session, resolved once per signed-in user.
sealed class SessionState {
  const SessionState();
}

final class SignedOut extends SessionState {
  const SignedOut({this.reason});
  final SignOutReason? reason;
}

final class SignedIn extends SessionState {
  const SignedIn(this.account, {this.status});
  final Account account;

  /// A dietitian's subscription standing (null for admins, and until the
  /// password has been changed).
  final SubscriptionStatus? status;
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
  subscriptionExpired,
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
      AsyncData(value: SignedIn(:final status?)) when !status.active =>
        SessionDestination.subscriptionExpired,
      AsyncData(value: SignedIn()) => SessionDestination.dietitian,
      AsyncError() => SessionDestination.error,
      _ => SessionDestination.loading,
    };

final sessionProvider = AsyncNotifierProvider<SessionNotifier, SessionState>(
  SessionNotifier.new,
);

/// The dietitian's subscription standing, for the banner and Settings.
final subscriptionStatusProvider = Provider<SubscriptionStatus?>((ref) {
  final s = ref.watch(sessionProvider).valueOrNull;
  return s is SignedIn ? s.status : null;
});

/// The dietitian's own subscription history, newest first. Read again
/// when the standing changes (a renewal or a lapse found on resume), so
/// the list under the card never contradicts it.
final AutoDisposeFutureProvider<List<Subscription>>
mySubscriptionHistoryProvider = FutureProvider.autoDispose<List<Subscription>>((
  ref,
) {
  ref.watch(
    subscriptionStatusProvider.select(
      (s) => (s?.active, s?.endsAt, s?.currentPackage),
    ),
  );
  return ref.watch(authServiceProvider).myHistory();
});

/// The signed-in account, for screens inside a signed-in area.
final currentAccountProvider = Provider<Account?>((ref) {
  final s = ref.watch(sessionProvider).valueOrNull;
  return s is SignedIn ? s.account : null;
});

class SessionNotifier extends AsyncNotifier<SessionState> {
  bool _disposed = false;

  /// Read once per build: the container may be gone by the time an
  /// awaited call returns, and reading through `ref` then throws.
  late AuthService _auth;

  /// Shared plan PDFs hold patient data: none outlives the session that
  /// wrote it (see [_clearSharedFiles]).
  late PdfShareService _sharedFiles;

  @override
  Future<SessionState> build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    _auth = ref.watch(authServiceProvider);
    _sharedFiles = ref.watch(pdfShareServiceProvider);
    return _resolve();
  }

  Future<SessionState> _resolve() async {
    final auth = _auth;
    if (auth.currentUserId == null) {
      // Also covers an app that was killed, or a session that ended
      // without [signOut], before its copies were removed.
      _clearSharedFiles();
      return SignedOut(reason: auth.takeSignOutReason());
    }
    try {
      final account = await auth.fetchAccount();
      if (account.disabled) {
        return await _signOutFor(SignOutReason.accountDisabled);
      }
      if (account.isAdmin || account.mustChangePassword) {
        return SignedIn(account);
      }
      return SignedIn(account, status: await auth.fetchStatus());
    } on AuthFailure catch (f) {
      final reason = switch (f.code) {
        AuthFailureCode.accountDisabled => SignOutReason.accountDisabled,
        AuthFailureCode.noAccount => SignOutReason.noAccount,
        AuthFailureCode.sessionExpired => SignOutReason.sessionExpired,
        _ => null,
      };
      // Network and the rest: stay signed in, show retry.
      if (reason == null) rethrow;
      return await _signOutFor(reason);
    }
  }

  /// The reason stays with the auth service: in the app the sign-out
  /// changes the user, so a new container shows the sign-in screen and
  /// takes the reason there (see AccountScope).
  Future<SessionState> _signOutFor(SignOutReason reason) async {
    try {
      await _auth.signOut(reason: reason);
    } finally {
      _clearSharedFiles();
    }
    return SignedOut(reason: reason);
  }

  /// Removes the PDF copies written for sharing, so the next person on
  /// this device cannot open them. Not awaited: the sign-in screen does
  /// not wait on the disk, and [PdfShareService.clear] reports its own
  /// failures (it never throws).
  void _clearSharedFiles() => unawaited(_sharedFiles.clear());

  void _set(AsyncValue<SessionState> value) {
    if (!_disposed) state = value;
  }

  /// Throws [AuthFailure]; on success the session moves on by itself.
  Future<void> signIn(String email, String password) async {
    await _auth.signIn(email: email, password: password);
    _set(await AsyncValue.guard(_resolve));
  }

  /// Throws [AuthFailure]. A session the backend says has ended signs out
  /// with the reason: Supabase Auth ended it (an admin reset the password,
  /// or an earlier change whose answer was lost), but the database accepts
  /// the access token until it expires, so a recheck would leave the user
  /// on a form that cannot work.
  Future<void> changePassword(
    String newPassword, {
    String? currentPassword,
  }) async {
    try {
      await _auth.changePassword(newPassword, currentPassword: currentPassword);
    } on AuthFailure catch (f) {
      if (f.code == AuthFailureCode.sessionExpired) {
        _set(AsyncData(await _signOutFor(SignOutReason.sessionExpired)));
      }
      rethrow;
    }
    _set(await AsyncValue.guard(_resolve));
  }

  Future<void> retry() async {
    _set(const AsyncLoading());
    _set(await AsyncValue.guard(_resolve));
  }

  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } finally {
      _clearSharedFiles();
    }
    _set(const AsyncData(SignedOut()));
  }

  /// A data call was refused by the request gate (disabled account,
  /// password change pending): look again, without leaving the screen
  /// unless the answer changed.
  Future<void> recheck() async => _set(await AsyncValue.guard(_resolve));

  /// Reads the dietitian's subscription standing again (the app came back
  /// to the foreground), so a renewal or a lapse shows without signing in
  /// again. Never throws. Offline or a server error keeps what is on
  /// screen; the next data call finds out. A refusal that concerns the
  /// account itself goes through [recheck].
  Future<void> refreshStatus() async {
    final before = state.valueOrNull;
    if (before is! SignedIn || before.status == null) return;
    try {
      final status = await _auth.fetchStatus();
      // Only if nothing else changed the session meanwhile.
      if (_disposed || !identical(state.valueOrNull, before)) return;
      _set(AsyncData(SignedIn(before.account, status: status)));
    } on AuthFailure catch (f) {
      debugLog('subscription status not refreshed: ${f.code.name}');
      if (f.code
          case AuthFailureCode.accountDisabled ||
              AuthFailureCode.noAccount ||
              AuthFailureCode.sessionExpired) {
        await recheck();
      }
    } on Exception catch (e) {
      // An answer that does not read: the standing on screen stays.
      debugLog('subscription status unreadable: ${e.runtimeType}');
    }
  }
}

/// Password rules, the same as the backend's (app/routers/account.py).
enum PasswordProblem { tooShort, tooLong, tooSimple }

/// Lengths and distinct characters count code points, as Python's `len`
/// and `set` do, so a password of emoji is judged the same on both sides;
/// "all digits" includes Arabic-Indic digits, as Python's `isdigit` does.
PasswordProblem? passwordProblem(String pw) {
  final chars = pw.runes;
  if (chars.length < 10) return PasswordProblem.tooShort;
  if (_utf8Length(pw) > 72) return PasswordProblem.tooLong;
  if (_allDigits.hasMatch(pw) || chars.toSet().length < 5) {
    return PasswordProblem.tooSimple;
  }
  return null;
}

final _allDigits = RegExp(r'^\p{Nd}+$', unicode: true);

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
