import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:nutri_flow/config/env.dart';
import 'package:nutri_flow/core/models/app_settings.dart';
import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/data/repositories/admin_profile_repository.dart';
import 'package:nutri_flow/data/repositories/image_upload.dart';
import 'package:nutri_flow/data/repositories/list_page.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/services/supabase_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum AdminFailureCode {
  emailTaken,
  packageInUse,

  /// The package was deactivated (or deleted) since it was offered.
  packageInactive,
  notFound,
  network,

  /// The server did not answer in time.
  timeout,
  forbidden,
  serviceNotConfigured,

  /// The server refused what was sent (a field it does not accept).
  invalidRequest,

  /// Too many admin actions in a short time; the server asks to wait.
  rateLimited,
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

  /// Public foods matching [query], a page at a time (the server sends
  /// at most 100 a page).
  Future<ListPage<SharedFood>> sharedFoods({
    String query = '',
    int page = 0,
    int pageSize = 100,
  });
  Future<void> setFoodHidden(String id, {required bool hidden});
  Future<void> deleteFood(String id);

  /// [dietitianId]'s clinic profile; null when none was set up yet.
  Future<DietitianProfile?> profile(String dietitianId);

  /// Creates or updates the profile of [DietitianProfile.ownerId] (one per
  /// dietitian) and returns the stored row.
  Future<DietitianProfile> saveProfile(DietitianProfile profile);

  /// Uploads [bytes] as [dietitianId]'s logo or photo and returns its new
  /// public URL. Throws [ImageUploadFailure] before anything is uploaded
  /// for bytes that are not a JPEG, PNG or WebP image or are over
  /// [maxImageUploadBytes].
  Future<String> uploadProfileImage(
    String dietitianId,
    Uint8List bytes,
    ProfileImageKind kind,
  );

  /// The app-wide settings (the support contact the PDF footer prints).
  /// Empty when the row is missing.
  Future<AppSettings> appSettings();

  /// Writes [settings] over the one settings row and returns what the
  /// server stored. A value the database's checks refuse is
  /// [AdminFailureCode.invalidRequest].
  Future<AppSettings> saveAppSettings(AppSettings settings);
}

final adminServiceProvider = Provider<AdminService>((ref) {
  final service = SupabaseAdminService(
    ref.watch(supabaseClientProvider),
    ref.watch(authServiceProvider),
  );
  ref.onDispose(service.close);
  return service;
});

class SupabaseAdminService implements AdminService {
  /// [httpClient], [serviceUrl], [timeout] and [compress] are for tests;
  /// the app uses the defaults.
  SupabaseAdminService(
    this._db,
    this._auth, {
    http.Client? httpClient,
    String? serviceUrl,
    this.timeout = defaultTimeout,
    ImageCompressor? compress,
  }) : _http = httpClient ?? http.Client(),
       _ownsHttp = httpClient == null,
       _serviceUrl = serviceUrl ?? Env.pdfServiceUrl,
       _profiles = AdminProfileRepository(_db, compress: compress);

  /// How long a backend call may take before it counts as failed: a call
  /// that never answers must not leave a button spinning for good.
  static const defaultTimeout = Duration(seconds: 30);

  final SupabaseClient _db;
  final AuthService _auth;
  final http.Client _http;
  final bool _ownsHttp;
  final String _serviceUrl;
  final AdminProfileRepository _profiles;
  final Duration timeout;

  /// Closes the HTTP client this service opened (not one passed in).
  void close() {
    if (_ownsHttp) _http.close();
  }

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on PostgrestException catch (e) {
      throw AdminFailure(switch (e.code) {
        '42501' => AdminFailureCode.forbidden,
        '23503' => AdminFailureCode.packageInUse,
        // A check constraint refused a value (a bad support phone, a web
        // address without its scheme).
        '23514' => AdminFailureCode.invalidRequest,
        _ when e.message.contains('package_in_use') =>
          AdminFailureCode.packageInUse,
        '22023' when e.message.contains('package is not active') =>
          AdminFailureCode.packageInactive,
        _ => AdminFailureCode.unknown,
      });
    } on StorageException catch (e) {
      // Size and type refusals are ImageUploadFailures already (see
      // refusalsAsImageFailure); what is left is a refused write or a
      // server error.
      debugLog('admin: storage refused: ${e.statusCode} ${e.error}');
      throw AdminFailure(switch (e.statusCode) {
        '401' || '403' => AdminFailureCode.forbidden,
        _ when e.message.contains('row-level security') =>
          AdminFailureCode.forbidden,
        _ => AdminFailureCode.unknown,
      });
    } on SocketException {
      throw const AdminFailure(AdminFailureCode.network);
    } on http.ClientException {
      throw const AdminFailure(AdminFailureCode.network);
    } on TimeoutException {
      throw const AdminFailure(AdminFailureCode.timeout);
    } on FormatException catch (e) {
      // A row whose dates or numbers do not read.
      debugLog('admin: unreadable row: $e');
      throw const AdminFailure(AdminFailureCode.unknown);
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
        if (!Env.isServiceUrlSecure(_serviceUrl)) {
          throw const AdminFailure(AdminFailureCode.serviceNotConfigured);
        }
        final token = await _auth.freshAccessToken();
        if (token == null) throw const AdminFailure(AdminFailureCode.forbidden);
        final r = await _http
            .post(
              Uri.parse('$_serviceUrl$path'),
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
              body: body == null ? null : jsonEncode(body),
            )
            .timeout(timeout);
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
    return DietitianPage([
      for (final r in list) DietitianSummary.fromMap(r),
    ], _total(list));
  });

  /// Every paged row carries `total`, the count of all matches. A page
  /// past the end has no rows, so no total: 0.
  static int _total(List<Map<String, dynamic>> rows) =>
      switch (rows.firstOrNull?['total']) {
        final num n => n.toInt(),
        _ => rows.length,
      };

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
    final id = p.id;
    final row = id == null
        ? await _db.from('packages').insert(p.toMap()).select().single()
        : await _db
              .from('packages')
              .update(p.toMap())
              .eq('id', id)
              .select()
              .single();
    return Package.fromMap(row);
  });

  @override
  Future<void> deletePackage(String id) =>
      _guard(() => _db.rpc<dynamic>('delete_package', params: {'package': id}));

  @override
  Future<ListPage<SharedFood>> sharedFoods({
    String query = '',
    int page = 0,
    int pageSize = 100,
  }) => _guard(() async {
    // Public foods only: a dietitian's private foods are not the admin's
    // to see. Hidden ones are included, marked.
    final rows = await _db.rpc<dynamic>(
      'search_foods',
      params: {
        'scope': 'public',
        'query': query.trim(),
        'by': 'food',
        'page': page,
        'page_size': pageSize,
      },
    );
    final list = _rows(rows);
    return ListPage([
      for (final r in list)
        SharedFood.fromMap({
          ...r,
          'owner': {'full_name': r['owner_name']},
        }),
    ], _total(list));
  });

  @override
  Future<void> setFoodHidden(String id, {required bool hidden}) => _guard(
    () => _db.from('exchange_foods').update({'hidden': hidden}).eq('id', id),
  );

  @override
  Future<void> deleteFood(String id) =>
      _guard(() => _db.from('exchange_foods').delete().eq('id', id));

  @override
  Future<DietitianProfile?> profile(String dietitianId) =>
      _guard(() => _profiles.fetchFor(dietitianId));

  @override
  Future<DietitianProfile> saveProfile(DietitianProfile profile) =>
      _guard(() => _profiles.save(profile));

  @override
  Future<String> uploadProfileImage(
    String dietitianId,
    Uint8List bytes,
    ProfileImageKind kind,
  ) => _guard(() => _profiles.uploadImage(dietitianId, bytes, kind));

  static const _appSettingsColumns =
      'support_phone,support_email,support_website';

  @override
  Future<AppSettings> appSettings() => _guard(() async {
    // A list, not maybeSingle(): postgrest's maybeSingle replaces a
    // refusal's code (42501) with the HTTP status, which would read as
    // unknown instead of forbidden.
    final rows = await _db
        .from('app_settings')
        .select(_appSettingsColumns)
        .eq('id', true)
        .limit(1);
    return switch (rows.firstOrNull) {
      final row? => AppSettings.fromMap(row),
      null => const AppSettings(),
    };
  });

  @override
  Future<AppSettings> saveAppSettings(AppSettings settings) => _guard(() async {
    final row = await _db
        .from('app_settings')
        .update(settings.toMap())
        .eq('id', true)
        .select(_appSettingsColumns)
        .single();
    return AppSettings.fromMap(row);
  });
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
/// `email_taken`, 404 only `not_found`, 422 `invalid_request`, 429
/// `rate_limited`), so the status alone decides.
AdminFailureCode? adminFailureForStatus(int status) => switch (status) {
  >= 200 && < 300 => null,
  409 => AdminFailureCode.emailTaken,
  404 => AdminFailureCode.notFound,
  401 || 403 => AdminFailureCode.forbidden,
  422 => AdminFailureCode.invalidRequest,
  429 => AdminFailureCode.rateLimited,
  _ => AdminFailureCode.unknown,
};
