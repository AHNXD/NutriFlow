import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:nutri_flow/config/env.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/services/supabase_client.dart';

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
  Future<void> setDisabled(String id, bool disabled);

  /// Returns the new temporary password (shown once).
  Future<String> resetPassword(String id);
  Future<List<Subscription>> history(String dietitianId);
  Future<Subscription> activate(String dietitianId, String packageId);
  Future<List<Package>> packages();
  Future<Package> savePackage(Package p);

  /// Throws [AdminFailure] `packageInUse` if anyone ever subscribed to it.
  Future<void> deletePackage(String id);
  Future<List<SharedFood>> sharedFoods({String query = ''});
  Future<void> setFoodHidden(String id, bool hidden);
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

  Future<Map<String, dynamic>> _post(String path, [Object? body]) =>
      _guard(() async {
        if (!Env.isPdfServiceConfigured) {
          throw const AdminFailure(AdminFailureCode.serviceNotConfigured);
        }
        final token = await _auth.freshAccessToken();
        final r = await _http.post(
          Uri.parse('${Env.pdfServiceUrl}$path'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: body == null ? null : jsonEncode(body),
        );
        final failure = adminFailureForResponse(r.statusCode, r.body);
        if (failure != null) throw AdminFailure(failure);
        return jsonDecode(r.body) as Map<String, dynamic>;
      });

  @override
  Future<AdminOverview> overview() => _guard(() async {
    final m = await _db.rpc<dynamic>('admin_overview');
    return AdminOverview.fromMap(m as Map<String, dynamic>);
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
    final list = [for (final r in rows as List) r as Map<String, dynamic>];
    return DietitianPage([
      for (final r in list) DietitianSummary.fromMap(r),
    ], list.isEmpty ? 0 : (list.first['total'] as num).toInt());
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
      summary: DietitianSummary.fromMap(r['account'] as Map<String, dynamic>),
      temporaryPassword: r['temporary_password'] as String,
    );
  }

  @override
  Future<void> setDisabled(String id, bool disabled) =>
      _post('/admin/dietitians/$id/${disabled ? 'disable' : 'enable'}');

  @override
  Future<String> resetPassword(String id) async =>
      (await _post(
            '/admin/dietitians/$id/reset-password',
          ))['temporary_password']
          as String;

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
        return Subscription.fromMap(row as Map<String, dynamic>);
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
      for (final r in rows as List)
        SharedFood.fromMap({
          ...r as Map<String, dynamic>,
          'owner': {'full_name': r['owner_name']},
        }),
    ];
  });

  @override
  Future<void> setFoodHidden(String id, bool hidden) => _guard(
    () => _db.from('exchange_foods').update({'hidden': hidden}).eq('id', id),
  );

  @override
  Future<void> deleteFood(String id) =>
      _guard(() => _db.from('exchange_foods').delete().eq('id', id));
}

/// The backend's answer to an admin call; null when it worked.
AdminFailureCode? adminFailureForResponse(int status, String body) {
  if (status >= 200 && status < 300) return null;
  String? code;
  try {
    final detail = (jsonDecode(body) as Map)['detail'];
    if (detail is Map) code = detail['code'] as String?;
  } catch (_) {}
  return switch ((status, code)) {
    (409, _) => AdminFailureCode.emailTaken,
    (404, _) => AdminFailureCode.notFound,
    (401 || 403, _) => AdminFailureCode.forbidden,
    _ => AdminFailureCode.unknown,
  };
}
