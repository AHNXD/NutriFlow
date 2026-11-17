import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:nutri_flow/config/env.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/services/supabase_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum AdminFailureCode {
  emailTaken,
  packageInUse,
  notFound,
  network,
  forbidden,
  serviceNotConfigured,
  unknown,
}

class AdminFailure implements Exception {
  const AdminFailure(this.code);
  final AdminFailureCode code;

  @override
  String toString() => 'AdminFailure(${code.name})';
}

/// Everything the admin area reads and writes. Account actions that need
/// Supabase Auth's admin API go through the backend service; the rest is
/// PostgREST, guarded by RLS and admin-only RPCs.
abstract interface class AdminService {
  Future<AdminOverview> overview();
  Future<DietitianPage> dietitians({
    String search = '',
    Standing? standing,
    int page = 0,
    int pageSize = 50,
  });
  Future<NewAccount> createDietitian({
    required String email,
    required String fullName,
    String? phone,
  });
  Future<void> setDisabled(String id, {required bool disabled});

  /// Returns the new temporary password (shown once).
  Future<String> resetPassword(String id);
  Future<List<Subscription>> history(String dietitianId);
  Future<Subscription> activate(String dietitianId, String packageId);
  Future<List<Package>> packages();
  Future<Package> savePackage(Package p);

  /// Throws [AdminFailure] `packageInUse` if anyone ever subscribed to it.
  Future<void> deletePackage(String id);
  Future<List<SharedFood>> sharedFoods({String query = ''});
  Future<void> setFoodHidden(String id, {required bool hidden});
  Future<void> deleteFood(String id);
}

final adminServiceProvider = Provider<AdminService>(
  (ref) => SupabaseAdminService(
    ref.watch(supabaseClientProvider),
    ref.watch(authServiceProvider),
  ),
);

class SupabaseAdminService implements AdminService {
  SupabaseAdminService(this._db, this._auth, {http.Client? httpClient})
    : _http = httpClient ?? http.Client();

  final SupabaseClient _db;
  final AuthService _auth;
  final http.Client _http;

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on PostgrestException catch (e) {
      throw AdminFailure(switch (e.code) {
        '42501' => AdminFailureCode.forbidden,
        '23503' => AdminFailureCode.packageInUse,
        _ when e.message.contains('package_in_use') =>
          AdminFailureCode.packageInUse,
        _ => AdminFailureCode.unknown,
      });
    } on SocketException {
      throw const AdminFailure(AdminFailureCode.network);
    } on http.ClientException {
      throw const AdminFailure(AdminFailureCode.network);
    }
  }

  /// A JSON object from the server, or [AdminFailureCode.unknown]: a
  /// malformed answer must surface as a failure, not as a crash.
  static Map<String, dynamic> _object(Object? value) => switch (value) {
    final Map<String, dynamic> m => m,
    _ => throw const AdminFailure(AdminFailureCode.unknown),
  };

  static List<Map<String, dynamic>> _rows(Object? value) => switch (value) {
    final List<Object?> rows => [for (final r in rows) _object(r)],
    _ => throw const AdminFailure(AdminFailureCode.unknown),
  };

  Future<Map<String, dynamic>> _post(String path, [Object? body]) =>
      _guard(() async {
        if (!Env.isPdfServiceConfigured) {
          throw const AdminFailure(AdminFailureCode.serviceNotConfigured);
        }
        final token = await _auth.freshAccessToken();
        if (token == null) throw const AdminFailure(AdminFailureCode.forbidden);
        final r = await _http.post(
          Uri.parse('${Env.pdfServiceUrl}$path'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: body == null ? null : jsonEncode(body),
        );
        return adminResponseJson(r.statusCode, r.body);
      });

  @override
  Future<AdminOverview> overview() => _guard(() async {
    final m = await _db.rpc<dynamic>('admin_overview');
    return AdminOverview.fromMap(_object(m));
  });

  @override
  Future<DietitianPage> dietitians({
    String search = '',
    Standing? standing,
    int page = 0,
    int pageSize = 50,
  }) => _guard(() async {
    final rows = await _db.rpc<dynamic>(
      'admin_dietitians',
      params: {
        'search': search.trim(),
        'status_filter': standing?.name,
        'page': page,
        'page_size': pageSize,
      },
    );
    final list = _rows(rows);
    final total = switch (list.firstOrNull?['total']) {
      final num n => n.toInt(),
      _ => list.length,
    };
    return DietitianPage([
      for (final r in list) DietitianSummary.fromMap(r),
    ], total);
  });

  @override
  Future<NewAccount> createDietitian({
    required String email,
    required String fullName,
    String? phone,
  }) async {
    final r = await _post('/admin/dietitians', {
      'email': email,
      'full_name': fullName,
      'phone': phone,
    });
    return NewAccount(
      summary: DietitianSummary.fromMap(_object(r['account'])),
      temporaryPassword: _password(r),
    );
  }

  static String _password(Map<String, dynamic> r) =>
      switch (r['temporary_password']) {
        final String pw when pw.isNotEmpty => pw,
        _ => throw const AdminFailure(AdminFailureCode.unknown),
      };

  @override
  Future<void> setDisabled(String id, {required bool disabled}) =>
      _post('/admin/dietitians/$id/${disabled ? 'disable' : 'enable'}');

  @override
  Future<String> resetPassword(String id) async =>
      _password(await _post('/admin/dietitians/$id/reset-password'));

  @override
  Future<List<Subscription>> history(String dietitianId) => _guard(() async {
    final rows = await _db
        .from('subscriptions')
        .select()
        .eq('dietitian_id', dietitianId)
        .order('starts_at', ascending: false);
    return [for (final r in rows) Subscription.fromMap(r)];
  });

  @override
  Future<Subscription> activate(String dietitianId, String packageId) =>
      _guard(() async {
        final row = await _db.rpc<dynamic>(
          'activate_subscription',
          params: {'dietitian': dietitianId, 'package': packageId},
        );
        return Subscription.fromMap(_object(row));
      });

  @override
  Future<List<Package>> packages() => _guard(() async {
    final rows = await _db
        .from('packages')
        .select()
        .order('active', ascending: false)
        .order('duration_days');
    return [for (final r in rows) Package.fromMap(r)];
  });

  @override
  Future<Package> savePackage(Package p) => _guard(() async {
    final row = p.id == null
        ? await _db.from('packages').insert(p.toMap()).select().single()
        : await _db
              .from('packages')
              .update(p.toMap())
              .eq('id', p.id!)
              .select()
              .single();
    return Package.fromMap(row);
  });

  @override
  Future<void> deletePackage(String id) =>
      _guard(() => _db.rpc<dynamic>('delete_package', params: {'package': id}));

  @override
  Future<List<SharedFood>> sharedFoods({String query = ''}) => _guard(() async {
    // Public foods only: a dietitian's private foods are not the admin's
    // to see. Hidden ones are included, marked.
    final rows = await _db.rpc<dynamic>(
      'search_foods',
      params: {
        'scope': 'public',
        'query': query.trim(),
        'by': 'food',
        'page': 0,
        'page_size': 100,
      },
    );
    return [
      for (final r in _rows(rows))
        SharedFood.fromMap({
          ...r,
          'owner': {'full_name': r['owner_name']},
        }),
    ];
  });

  @override
  Future<void> setFoodHidden(String id, {required bool hidden}) => _guard(
    () => _db.from('exchange_foods').update({'hidden': hidden}).eq('id', id),
  );

  @override
  Future<void> deleteFood(String id) =>
      _guard(() => _db.from('exchange_foods').delete().eq('id', id));
}

/// The backend's answer to an admin call: its JSON object when it worked,
/// otherwise the [AdminFailure] it stands for. A success whose body is not
/// a JSON object (a proxy's page, a truncated reply) is a failure too.
Map<String, dynamic> adminResponseJson(int status, String body) {
  final failure = adminFailureForStatus(status);
  if (failure != null) throw AdminFailure(failure);
  try {
    if (jsonDecode(body) case final Map<String, dynamic> m) return m;
  } on FormatException catch (e) {
    debugLog('admin: unreadable answer ($status): $e');
  }
  throw const AdminFailure(AdminFailureCode.unknown);
}

/// The failure an HTTP status stands for; null when it worked. The
/// backend sends one code per status for these routes (409 is only ever
/// `email_taken`, 404 only `not_found`), so the status alone decides.
AdminFailureCode? adminFailureForStatus(int status) => switch (status) {
  >= 200 && < 300 => null,
  409 => AdminFailureCode.emailTaken,
  404 => AdminFailureCode.notFound,
  401 || 403 => AdminFailureCode.forbidden,
  _ => AdminFailureCode.unknown,
};
