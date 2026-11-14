import 'dart:async';

import 'package:nutri_flow/models/account.dart';
import 'package:nutri_flow/services/auth_service.dart';

const sampleDietitian = Account(
  id: 'u-diet',
  email: 'lina@clinic.io',
  fullName: 'د. لينا مراد',
  role: AccountRole.dietitian,
);

const sampleAdmin = Account(
  id: 'u-admin',
  email: 'admin@clinic.io',
  fullName: 'مسؤول النظام',
  role: AccountRole.admin,
);

/// Sign-in without a server. Starts signed in as [account] unless
/// [signedIn] is false; [password] is what signs in.
class FakeAuthService implements AuthService {
  FakeAuthService({
    this.account = sampleDietitian,
    bool signedIn = true,
    this.password = 'correct-horse-9',
  }) : _uid = signedIn ? account.id : null;

  Account account;
  final String password;
  String? _uid;
  SignOutReason? _reason;
  final _changes = StreamController<String?>.broadcast();

  /// Make the next call fail with this code.
  AuthFailureCode? signInFailure;
  AuthFailureCode? fetchFailure;
  AuthFailureCode? changeFailure;

  int signOuts = 0;
  final changedPasswords = <String>[];

  @override
  String? get currentUserId => _uid;

  @override
  Stream<String?> get userIdChanges => _changes.stream;

  void _setUid(String? id) {
    _uid = id;
    _changes.add(id);
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    final f = signInFailure;
    if (f != null) throw AuthFailure(f);
    if (email.trim().toLowerCase() != account.email ||
        password != this.password) {
      throw const AuthFailure(AuthFailureCode.invalidCredentials);
    }
    _setUid(account.id);
  }

  @override
  Future<void> signOut({SignOutReason? reason}) async {
    signOuts++;
    _reason = reason;
    _setUid(null);
  }

  @override
  SignOutReason? takeSignOutReason() {
    final r = _reason;
    _reason = null;
    return r;
  }

  @override
  Future<Account> fetchAccount() async {
    if (_uid == null) throw const AuthFailure(AuthFailureCode.sessionExpired);
    final f = fetchFailure;
    if (f != null) throw AuthFailure(f);
    return account;
  }

  @override
  Future<void> changePassword(String newPassword) async {
    final f = changeFailure;
    if (f != null) throw AuthFailure(f);
    changedPasswords.add(newPassword);
    account = account.copyWith(mustChangePassword: false);
  }

  @override
  Future<String?> freshAccessToken() async =>
      _uid == null ? null : 'fake-token';
}
