import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nutri_flow/core/models/app_settings.dart';
import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:nutri_flow/data/repositories/admin_profile_repository.dart';
import 'package:nutri_flow/data/repositories/image_upload.dart';
import 'package:nutri_flow/services/admin_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/repositories/image_bytes.dart';
import '../support/app_harness.dart';

/// The admin service on a database that answers every call with [status]
/// and [body].
SupabaseAdminService _service(int status, Map<String, Object> body) {
  final db = SupabaseClient(
    'https://db.test',
    'anon-key',
    httpClient: MockClient(
      (req) async => http.Response(
        jsonEncode(body),
        status,
        headers: {'content-type': 'application/json'},
        request: req,
      ),
    ),
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  addTearDown(db.dispose);
  final service = SupabaseAdminService(
    db,
    FakeAuthService(account: sampleAdmin),
    httpClient: MockClient((_) async => http.Response('{}', 500)),
    // The bytes go up as they are: no codec in a unit test.
    compress: (bytes) async => bytes,
  );
  addTearDown(service.close);
  return service;
}

/// The admin service on a database that answers with [body] and keeps
/// every request it was sent in [requests].
SupabaseAdminService _recording(List<http.Request> requests, Object body) {
  final db = SupabaseClient(
    'https://db.test',
    'anon-key',
    httpClient: MockClient((req) async {
      requests.add(req);
      return http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json'},
        request: req,
      );
    }),
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  addTearDown(db.dispose);
  final service = SupabaseAdminService(
    db,
    FakeAuthService(account: sampleAdmin),
    httpClient: MockClient((_) async => http.Response('{}', 500)),
  );
  addTearDown(service.close);
  return service;
}

Future<AdminFailureCode?> _failureOf(Future<Object?> call) async {
  try {
    await call;
    return null;
  } on AdminFailure catch (f) {
    return f.code;
  }
}

void main() {
  test(
    'a package deactivated since it was offered is its own failure',
    () async {
      final s = _service(400, {
        'code': '22023',
        'message': 'package is not active',
      });
      expect(
        await _failureOf(s.activate('d1', 'p1')),
        AdminFailureCode.packageInactive,
      );
    },
  );

  test('a refused field and a rate limit are their own failures', () {
    expect(adminFailureForStatus(422), AdminFailureCode.invalidRequest);
    expect(adminFailureForStatus(429), AdminFailureCode.rateLimited);
    expect(adminFailureForStatus(409), AdminFailureCode.emailTaken);
    expect(adminFailureForStatus(500), AdminFailureCode.unknown);
    expect(adminFailureForStatus(201), isNull);
  });

  test('a profile write the database refuses (42501, a dietitian or a '
      'crafted request) is forbidden', () async {
    final s = _service(403, {
      'code': '42501',
      'message': 'the clinic profile is managed by the administrator',
    });
    expect(
      await _failureOf(
        s.saveProfile(const DietitianProfile(id: '', ownerId: 'd1')),
      ),
      AdminFailureCode.forbidden,
    );
  });

  test('an image upload the storage refuses is forbidden; a size refusal '
      'is the image failure', () async {
    final forbidden = _service(403, {
      'statusCode': '403',
      'error': 'Unauthorized',
      'message': 'new row violates row-level security policy',
    });
    expect(
      await _failureOf(
        forbidden.uploadProfileImage('d1', png(), ProfileImageKind.logo),
      ),
      AdminFailureCode.forbidden,
    );

    final tooLarge = _service(413, {
      'statusCode': '413',
      'error': 'Payload too large',
      'message': 'The object exceeded the maximum allowed size',
    });
    await expectLater(
      tooLarge.uploadProfileImage('d1', png(), ProfileImageKind.logo),
      throwsA(
        isA<ImageUploadFailure>().having(
          (f) => f.code,
          'code',
          ImageUploadFailureCode.tooLarge,
        ),
      ),
    );
  });

  group('app settings', () {
    const row = {
      'support_phone': '+961 1 234 567',
      'support_email': 'support@nutriflow.app',
      'support_website': 'https://nutriflow.app',
    };

    test('read: the one row, the three contact columns', () async {
      final requests = <http.Request>[];
      final s = _recording(requests, [row]);
      final settings = await s.appSettings();
      expect(settings.supportPhone, '+961 1 234 567');
      expect(settings.supportWebsite, 'https://nutriflow.app');
      final r = requests.single;
      expect(r.method, 'GET');
      expect(r.url.path, '/rest/v1/app_settings');
      expect(r.url.queryParameters, {
        'select': 'support_phone,support_email,support_website',
        'id': 'eq.true',
        'limit': '1',
      });
    });

    test('read: no row is empty settings', () async {
      final s = _recording(<http.Request>[], <Object>[]);
      expect((await s.appSettings()).isEmpty, isTrue);
    });

    test('save: one update of the one row, cleared values as null, the '
        'stored row returned', () async {
      final requests = <http.Request>[];
      final s = _recording(requests, {...row, 'support_email': null});
      final saved = await s.saveAppSettings(
        AppSettings.fromForm(
          phone: '+961 1 234 567',
          email: '',
          website: 'https://nutriflow.app',
        ),
      );
      expect(saved.supportEmail, isNull);
      expect(saved.supportPhone, '+961 1 234 567');
      final r = requests.single;
      expect(r.method, 'PATCH');
      expect(r.url.path, '/rest/v1/app_settings');
      expect(r.url.queryParameters, {
        'id': 'eq.true',
        'select': 'support_phone,support_email,support_website',
      });
      expect(jsonDecode(r.body), {
        'support_phone': '+961 1 234 567',
        'support_email': null,
        'support_website': 'https://nutriflow.app',
      });
    });

    test('a value the database checks refuse (23514) is an invalid '
        'request', () async {
      final s = _service(400, {
        'code': '23514',
        'message':
            'new row for relation "app_settings" violates check constraint '
            '"app_settings_support_phone_check"',
      });
      expect(
        await _failureOf(s.saveAppSettings(const AppSettings())),
        AdminFailureCode.invalidRequest,
      );
    });

    test('a non-admin is forbidden', () async {
      final s = _service(403, {
        'code': '42501',
        'message': 'permission denied for table app_settings',
      });
      expect(await _failureOf(s.appSettings()), AdminFailureCode.forbidden);
    });
  });
}
