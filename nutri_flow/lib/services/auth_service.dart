import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:nutri_flow/config/env.dart';
import 'package:nutri_flow/core/models/account.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/services/supabase_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Why a sign-in or account call failed, as something the UI can word.
enum AuthFailureCode {
  invalidCredentials,
  rateLimited,
  network,
  sessionExpired,
  accountDisabled,
  noAccount,
  weakPassword,
  passwordUnchanged,

  /// A voluntary change whose current password was missing or wrong.
  currentPasswordWrong,
  serviceNotConfigured,
  unknown,
}

class AuthFailure implements Exception {
  const AuthFailure(this.code);
  final AuthFailureCode code;

  @override
  String toString() => 'AuthFailure(${code.name})';
}

/// Why the app signed the user out by itself, shown on the sign-in screen.
enum SignOutReason { accountDisabled, noAccount, sessionExpired }

/// Sign-in, the session and the caller's own account.
abstract interface class AuthService {
  /// The signed-in user, or null.
  String? get currentUserId;

  /// Emits the user id whenever it changes (null when signed out).
  Stream<String?> get userIdChanges;

  /// Throws [AuthFailure].
  Future<void> signIn({required String email, required String password});

  /// Forgets the session on the device and revokes it on the server.
  /// Never throws: offline, the device still forgets the session.
  Future<void> signOut({SignOutReason? reason});

  /// The reason for the last automatic sign-out, once.
  SignOutReason? takeSignOutReason();

  /// The caller's `accounts` row. Throws [AuthFailure].
  Future<Account> fetchAccount();

  /// Sets a new password and clears the forced change, then signs in again
  /// with it (the server ends every session of the account). A voluntary
  /// change (not the forced one after a temporary password) must prove
  /// who is asking with [currentPassword]. Throws [AuthFailure].
  Future<void> changePassword(String newPassword, {String? currentPassword});

  /// The caller's subscription standing (my_status). Throws [AuthFailure].
  Future<SubscriptionStatus> fetchStatus();

  /// The caller's own subscription history, newest first.
  Future<List<Subscription>> myHistory();

  /// A current access token for the backend service, refreshed first if
  /// it is about to expire. Null when there is no session or the server
  /// refused the refresh; throws [AuthFailure] ([AuthFailureCode.network])
  /// when the refresh could not reach the server.
  Future<String?> freshAccessToken();
}

final authServiceProvider = Provider<AuthService>(
  (ref) => SupabaseAuthService(ref.watch(supabaseClientProvider)),
);

class SupabaseAuthService implements AuthService {
  SupabaseAuthService(
    this._client, {
    http.Client? httpClient,
    String serviceUrl = Env.pdfServiceUrl,
    this.timeout = serviceTimeout,
  }) : _http = httpClient ?? http.Client(),
       // `https://host/` and `https://host` are the same service.
       _serviceUrl = serviceUrl.replaceFirst(RegExp(r'/+$'), '');

  /// How long a call (sign-in, the account, the backend service) may take
  /// before it counts as offline: a connection that never answers must
  /// not leave a spinner with no way out.
  static const serviceTimeout = Duration(seconds: 30);

  final Duration timeout;

  final SupabaseClient _client;
  final http.Client _http;
  final String _serviceUrl;
  SignOutReason? _reason;

  GoTrueClient get _auth => _client.auth;

  @override
  String? get currentUserId => _auth.currentSession?.user.id;

  @override
  Stream<String?> get userIdChanges =>
      _auth.onAuthStateChange.map((s) => s.session?.user.id).distinct();

  @override
  Future<void> signIn({required String email, required String password}) async {
    try {
      await _auth
          .signInWithPassword(email: email.trim(), password: password)
          .timeout(timeout);
    } on AuthRetryableFetchException catch (e) {
      // GoTrue wraps a request that never reached the server (offline,
      // DNS, TLS) as a retryable fetch error with no status; with a status
      // it is a 5xx from the server.
      throw AuthFailure(
        e.statusCode == null
            ? AuthFailureCode.network
            : AuthFailureCode.unknown,
      );
    } on AuthException catch (e) {
      throw AuthFailure(failureForAuthException(e.statusCode, e.code));
    } on IOException {
      throw const AuthFailure(AuthFailureCode.network);
    } on http.ClientException {
      throw const AuthFailure(AuthFailureCode.network);
    } on TimeoutException {
      throw const AuthFailure(AuthFailureCode.network);
    }
  }

  @override
  Future<void> signOut({SignOutReason? reason}) async {
    _reason = reason;
    try {
      // Forgets the session on the device first, then revokes this
      // session's refresh token on the server.
      await _auth.signOut();
    } on Exception catch (e) {
      // Offline: the server-side revoke failed. The device has already
      // forgotten the session; make sure of it.
      debugLog('sign-out revoke failed: ${e.runtimeType}');
      if (_auth.currentSession != null) {
        try {
          await _auth.signOut();
        } on Exception catch (e) {
          debugLog('sign-out failed: ${e.runtimeType}');
        }
      }
    }
  }

  @override
  SignOutReason? takeSignOutReason() {
    final r = _reason;
    _reason = null;
    return r;
  }

  @override
  Future<Account> fetchAccount() async {
    final uid = currentUserId;
    if (uid == null) throw const AuthFailure(AuthFailureCode.sessionExpired);
    final row = await _gated(
      () => _client.from('accounts').select().eq('id', uid).maybeSingle(),
    );
    if (row == null) throw const AuthFailure(AuthFailureCode.noAccount);
    return Account.fromMap(row);
  }

  @override
  Future<SubscriptionStatus> fetchStatus() async {
    final m = await _gated(() => _client.rpc<dynamic>('my_status'));
    if (m == null) throw const AuthFailure(AuthFailureCode.noAccount);
    if (m is! Map<String, dynamic>) {
      debugLog('my_status: unexpected ${m.runtimeType}');
      throw const AuthFailure(AuthFailureCode.unknown);
    }
    return SubscriptionStatus.fromMap(m);
  }

  /// A database call behind the request gate, its failures as
  /// [AuthFailure]s. The client refreshes an expired access token before
  /// the request: a refresh that could not reach the server is a network
  /// failure, one the server refused (refresh token revoked) an ended
  /// session.
  Future<T> _gated<T>(Future<T> Function() call) async {
    try {
      return await call().timeout(timeout);
    } on PostgrestException catch (e) {
      throw AuthFailure(failureForGateCode(e.code));
    } on AuthRetryableFetchException catch (e) {
      throw AuthFailure(
        e.statusCode == null
            ? AuthFailureCode.network
            : AuthFailureCode.unknown,
      );
    } on AuthException {
      throw const AuthFailure(AuthFailureCode.sessionExpired);
    } on IOException {
      throw const AuthFailure(AuthFailureCode.network);
    } on http.ClientException {
      throw const AuthFailure(AuthFailureCode.network);
    } on TimeoutException {
      throw const AuthFailure(AuthFailureCode.network);
    }
  }

  @override
  Future<List<Subscription>> myHistory() async {
    final uid = currentUserId;
    if (uid == null) return const [];
    final rows = await _client
        .from('subscriptions')
        .select()
        .eq('dietitian_id', uid)
        .order('starts_at', ascending: false);
    return [for (final r in rows) Subscription.fromMap(r)];
  }

  @override
  Future<void> changePassword(
    String newPassword, {
    String? currentPassword,
  }) async {
    if (!Env.isServiceUrlSecure(_serviceUrl)) {
      throw const AuthFailure(AuthFailureCode.serviceNotConfigured);
    }
    final token = await _requireAccessToken();
    final http.Response r;
    try {
      r = await _http
          .post(
            Uri.parse('$_serviceUrl/account/password'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'new_password': newPassword,
              'current_password': ?currentPassword,
            }),
          )
          .timeout(timeout);
    } on IOException {
      throw const AuthFailure(AuthFailureCode.network);
    } on http.ClientException {
      throw const AuthFailure(AuthFailureCode.network);
    } on TimeoutException {
      throw const AuthFailure(AuthFailureCode.network);
    }
    final failure = failureForPasswordResponse(r.statusCode, r.body);
    if (failure != null) throw AuthFailure(failure);
    await _signInAgain(newPassword);
  }

  /// Setting the password ended every session of the account on the
  /// server, this device's too: sign in again with the new one. When that
  /// fails the device signs out, so the user signs in with the new
  /// password instead of keeping a session that can no longer refresh.
  Future<void> _signInAgain(String newPassword) async {
    final email = _auth.currentUser?.email;
    try {
      if (email == null) {
        throw const AuthFailure(AuthFailureCode.sessionExpired);
      }
      await signIn(email: email, password: newPassword);
    } on AuthFailure catch (f) {
      debugLog('sign-in after password change failed: ${f.code.name}');
      await signOut(reason: SignOutReason.sessionExpired);
    }
  }

  @override
  Future<String?> freshAccessToken() async {
    try {
      return await _requireAccessToken();
    } on AuthFailure catch (f) {
      // Offline is not an ended session: callers read no token as one
      // (an admin action as "not allowed").
      if (f.code == AuthFailureCode.network) rethrow;
      debugLog('no access token: ${f.code.name}');
      return null;
    }
  }

  /// The current access token, refreshed first if it expires within a
  /// minute. Throws [AuthFailure]: [AuthFailureCode.network] when the
  /// refresh could not reach the server (the session may well still hold),
  /// [AuthFailureCode.sessionExpired] when there is no session or the
  /// server refused the refresh.
  Future<String> _requireAccessToken() async {
    final s = _auth.currentSession;
    if (s == null) throw const AuthFailure(AuthFailureCode.sessionExpired);
    final expiresAt = s.expiresAt;
    final soon = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 60; // seconds
    if (expiresAt == null || expiresAt > soon) return s.accessToken;
    final AuthResponse refreshed;
    try {
      refreshed = await _auth.refreshSession().timeout(timeout);
    } on AuthRetryableFetchException catch (e) {
      throw AuthFailure(
        e.statusCode == null
            ? AuthFailureCode.network
            : AuthFailureCode.unknown,
      );
    } on AuthException {
      throw const AuthFailure(AuthFailureCode.sessionExpired);
    } on IOException {
      throw const AuthFailure(AuthFailureCode.network);
    } on http.ClientException {
      throw const AuthFailure(AuthFailureCode.network);
    } on TimeoutException {
      throw const AuthFailure(AuthFailureCode.network);
    }
    final token = refreshed.session?.accessToken;
    if (token == null) throw const AuthFailure(AuthFailureCode.sessionExpired);
    return token;
  }
}

/// Supabase Auth's answer to a sign-in, as a failure code.
AuthFailureCode failureForAuthException(String? status, String? code) {
  // Disabling an account bans it; Supabase Auth refuses a banned user's
  // sign-in with a 400, so this comes before the 400 rule below.
  if (code == 'user_banned') return AuthFailureCode.accountDisabled;
  if (status == '429' || code == 'over_request_rate_limit') {
    return AuthFailureCode.rateLimited;
  }
  if (code == 'invalid_credentials' || status == '400') {
    return AuthFailureCode.invalidCredentials;
  }
  return AuthFailureCode.unknown;
}

/// The database request gate's codes (see check_request()).
AuthFailureCode failureForGateCode(String? code) => switch (code) {
  'account_disabled' => AuthFailureCode.accountDisabled,
  'no_account' => AuthFailureCode.noAccount,
  'PGRST301' || 'PGRST303' => AuthFailureCode.sessionExpired,
  _ => AuthFailureCode.unknown,
};

/// The backend's answer to POST /account/password; null when it worked.
AuthFailureCode? failureForPasswordResponse(int status, String body) {
  if (status >= 200 && status < 300) return null;
  String? code;
  try {
    if (jsonDecode(body) case {'detail': {'code': final String c}}) code = c;
  } on FormatException {
    // Not JSON (a proxy's error page): the status alone decides.
  }
  return switch ((status, code)) {
    (401, _) => AuthFailureCode.sessionExpired,
    (403, 'account_disabled') => AuthFailureCode.accountDisabled,
    (403, 'current_password_wrong') => AuthFailureCode.currentPasswordWrong,
    (403, 'no_account') => AuthFailureCode.noAccount,
    (422, 'password_unchanged') => AuthFailureCode.passwordUnchanged,
    (422, _) => AuthFailureCode.weakPassword,
    (429, _) => AuthFailureCode.rateLimited,
    _ => AuthFailureCode.unknown,
  };
}
