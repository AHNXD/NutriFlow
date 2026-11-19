import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/config/env.dart';

/// A JWT-shaped key with [claims] as its payload (the signature is never
/// checked by the app, only the role claim is read).
String _jwt(Map<String, Object?> claims) {
  String part(Object o) =>
      base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part(claims)}.c2ln';
}

void main() {
  test('a service URL without a host is not configured', () {
    // `PDF_SERVICE_URL=https://` (a half-filled build setting) used to
    // count as configured and send tokens nowhere.
    expect(Env.isServiceUrlSecure('https://'), isFalse);
    expect(Env.isServiceUrlSecure('https:'), isFalse);
    expect(Env.isServiceUrlSecure('pdf.example.com'), isFalse);
    expect(Env.isServiceUrlSecure('https://pdf.example.com/'), isTrue);
  });

  group('service URLs', () {
    test('a release build accepts https only, even to this machine', () {
      for (final url in [
        'http://pdf.example.com',
        'http://localhost:8000',
        'http://127.0.0.1:8000',
        'http://10.0.2.2:8000',
        'ftp://pdf.example.com',
        'ws://pdf.example.com',
      ]) {
        expect(
          Env.isServiceUrlSecure(url, allowLocalHttp: false),
          isFalse,
          reason: url,
        );
      }
      expect(
        Env.isServiceUrlSecure(
          'https://pdf.example.com',
          allowLocalHttp: false,
        ),
        isTrue,
      );
    });

    test('a debug build also accepts plain http to this machine only', () {
      expect(Env.isServiceUrlSecure('http://localhost:8000'), isTrue);
      expect(Env.isServiceUrlSecure('http://10.0.2.2:8000'), isTrue);
      expect(Env.isServiceUrlSecure('http://pdf.example.com'), isFalse);
      // A host that only starts like this machine's name is somewhere else.
      expect(Env.isServiceUrlSecure('http://localhost.evil.test'), isFalse);
    });

    test('credentials in the URL are refused', () {
      expect(Env.isServiceUrlSecure('https://u:p@pdf.example.com'), isFalse);
    });
  });

  group('the Supabase key', () {
    test('a publishable key or an anon JWT may ship in the app', () {
      expect(Env.isPublishableKey('sb_publishable_abc123'), isTrue);
      expect(Env.isPublishableKey(_jwt({'role': 'anon', 'iss': 's'})), isTrue);
    });

    test('a secret key, a service-role JWT or anything else is refused', () {
      for (final key in [
        'sb_secret_abc123',
        'sb_publishable_',
        _jwt({'role': 'service_role'}),
        _jwt({'role': 'authenticated'}),
        _jwt({'iss': 'supabase'}),
        _jwt({'role': 1}),
        'not.a.jwt',
        'eyJ.eyJ.sig',
        'anon',
      ]) {
        expect(Env.isPublishableKey(key), isFalse, reason: key);
      }
    });
  });

  group('the Supabase settings', () {
    const url = 'https://project.supabase.co';
    const key = 'sb_publishable_abc123';

    test('https and a publishable key are configured', () {
      expect(Env.supabaseConfigProblem(url, key), isNull);
      expect(Env.supabaseConfigProblem(url, _jwt({'role': 'anon'})), isNull);
    });

    test('missing values are not configured', () {
      expect(Env.supabaseConfigProblem('', key), SupabaseConfigProblem.missing);
      expect(Env.supabaseConfigProblem(url, ''), SupabaseConfigProblem.missing);
    });

    test('a plain http URL is not configured', () {
      expect(
        Env.supabaseConfigProblem('http://project.supabase.co', key),
        SupabaseConfigProblem.insecureUrl,
      );
      expect(
        Env.supabaseConfigProblem(
          'http://127.0.0.1:54321',
          key,
          allowLocalHttp: false,
        ),
        SupabaseConfigProblem.insecureUrl,
      );
      // Local Supabase (`supabase start`) in a debug build.
      expect(Env.supabaseConfigProblem('http://127.0.0.1:54321', key), isNull);
    });

    test('a secret key is not configured', () {
      expect(
        Env.supabaseConfigProblem(url, 'sb_secret_abc123'),
        SupabaseConfigProblem.notPublishableKey,
      );
      expect(
        Env.supabaseConfigProblem(url, _jwt({'role': 'service_role'})),
        SupabaseConfigProblem.notPublishableKey,
      );
    });

    test('a build without settings opens the setup screen', () {
      // Tests are built without --dart-define values.
      expect(Env.isSupabaseConfigured, isFalse);
      expect(Env.isPdfServiceConfigured, isFalse);
    });
  });
}
