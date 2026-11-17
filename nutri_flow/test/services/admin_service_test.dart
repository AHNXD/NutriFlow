import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nutri_flow/services/admin_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
}
