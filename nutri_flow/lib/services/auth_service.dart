import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:nutri_flow/config/env.dart';
import 'package:nutri_flow/core/models/account.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/services/supabase_client.dart';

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

  /// Revokes the session on the server, then forgets it on the device.
  Future<void> signOut({SignOutReason? reason});

  /// The reason for the last automatic sign-out, once.
  SignOutReason? takeSignOutReason();

  /// The caller's `accounts` row. Throws [AuthFailure].
  Future<Account> fetchAccount();

  /// Sets a new password and clears the forced change. Throws [AuthFailure].
  Future<void> changePassword(String newPassword);

  /// The caller's subscription standing (my_status). Throws [AuthFailure].
  Future<SubscriptionStatus> fetchStatus();

  /// The caller's own subscription history, newest first.
  Future<List<Subscription>> myHistory();

  /// A current access token for the backend service, refreshed first if
  /// it is about to expire.
  Future<String?> freshAccessToken();
}

final authServiceProvider = Provider<AuthService>(
  (ref) => SupabaseAuthService(ref.watch(supabaseClientProvider)),
);

class SupabaseAuthService implements AuthService {
  SupabaseAuthService(this._client, {http.Client? httpClient})
    : _http = httpClient ?? http.Client();

  final SupabaseClient _client;
  final http.Client _http;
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
      await _auth.signInWithPassword(email: email.trim(), password: password);
    } on AuthException catch (e) {
      throw AuthFailure(failureForAuthException(e.statusCode, e.code));
    } on SocketException {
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
      // Revokes this session's refresh token on the server.
      await _auth.signOut();
    } catch (_) {
      // Offline: the server-side revoke failed, but the device must still
      // forget the session.
      await _auth.signOut(scope: SignOutScope.local).catchError((_) {});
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
    try {
      final row = await _client
          .from('accounts')
          .select()
          .eq('id', uid)
          .maybeSingle();
      if (row == null) throw const AuthFailure(AuthFailureCode.noAccount);
      return Account.fromMap(row);
    } on PostgrestException catch (e) {
      throw AuthFailure(failureForGateCode(e.code));
    } on SocketException {
      throw const AuthFailure(AuthFailureCode.network);
    } on http.ClientException {
      throw const AuthFailure(AuthFailureCode.network);
    }
  }

  @override
  Future<SubscriptionStatus> fetchStatus() async {
    try {
      final m = await _client.rpc<dynamic>('my_status');
      if (m == null) throw const AuthFailure(AuthFailureCode.noAccount);
      return SubscriptionStatus.fromMap(m as Map<String, dynamic>);
    } on PostgrestException catch (e) {
      throw AuthFailure(failureForGateCode(e.code));
    } on SocketException {
      throw const AuthFailure(AuthFailureCode.network);
    } on http.ClientException {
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
  Future<void> changePassword(String newPassword) async {
    if (!Env.isPdfServiceConfigured) {
      throw const AuthFailure(AuthFailureCode.serviceNotConfigured);
    }
    final token = await freshAccessToken();
    if (token == null) throw const AuthFailure(AuthFailureCode.sessionExpired);
    final http.Response r;
    try {
      r = await _http.post(
        Uri.parse('${Env.pdfServiceUrl}/account/password'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'new_password': newPassword}),
      );
    } on SocketException {
      throw const AuthFailure(AuthFailureCode.network);
    } on http.ClientException {
      throw const AuthFailure(AuthFailureCode.network);
    }
    final failure = failureForPasswordResponse(r.statusCode, r.body);
    if (failure != null) throw AuthFailure(failure);
  }

  @override
  Future<String?> freshAccessToken() async {
    final s = _auth.currentSession;
    if (s == null) return null;
    final expiresAt = s.expiresAt;
    final soon = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 60; // seconds
    if (expiresAt != null && expiresAt <= soon) {
      try {
        final refreshed = await _auth.refreshSession();
        return refreshed.session?.accessToken;
      } catch (_) {
        return null;
      }
    }
    return s.accessToken;
  }
}

/// Supabase Auth's answer to a sign-in, as a failure code.
AuthFailureCode failureForAuthException(String? status, String? code) {
  if (status == '429' || code == 'over_request_rate_limit') {
    return AuthFailureCode.rateLimited;
  }
  if (code == 'invalid_credentials' || status == '400') {
    return AuthFailureCode.invalidCredentials;
  }
  if (code == 'user_banned') return AuthFailureCode.accountDisabled;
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
    final detail = (jsonDecode(body) as Map)['detail'];
    if (detail is Map) code = detail['code'] as String?;
  } catch (_) {}
  return switch ((status, code)) {
    (401, _) => AuthFailureCode.sessionExpired,
    (403, 'account_disabled') => AuthFailureCode.accountDisabled,
    (403, 'no_account') => AuthFailureCode.noAccount,
    (422, 'password_unchanged') => AuthFailureCode.passwordUnchanged,
    (422, _) => AuthFailureCode.weakPassword,
    (429, _) => AuthFailureCode.rateLimited,
    _ => AuthFailureCode.unknown,
  };
}
