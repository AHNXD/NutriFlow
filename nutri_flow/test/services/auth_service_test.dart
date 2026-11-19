import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide SignOutReason;

/// A JWT the client can read the expiry of (the signature is not checked
/// on the device).
String _jwt({required Duration expiresIn}) {
  String part(Map<String, Object> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  final exp = DateTime.now().add(expiresIn).millisecondsSinceEpoch ~/ 1000;
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.'
      '${part({'sub': 'u-diet', 'exp': exp})}.sig';
}

String _sessionJson({
  Duration expiresIn = const Duration(hours: 1),
  String refreshToken = 'refresh-1',
}) => jsonEncode({
  'access_token': _jwt(expiresIn: expiresIn),
  'token_type': 'bearer',
  'expires_in': expiresIn.inSeconds,
  'refresh_token': refreshToken,
  'user': {
    'id': 'u-diet',
    'email': 'lina@clinic.io',
    'aud': 'authenticated',
    'app_metadata': <String, Object>{},
    'user_metadata': <String, Object>{},
    'created_at': '2026-01-01T00:00:00Z',
  },
});

/// A Supabase client whose every request goes to [handler].
SupabaseClient _client(MockClientHandler handler) {
  final client = SupabaseClient(
    'https://db.test',
    'anon-key',
    httpClient: MockClient(handler),
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  addTearDown(client.dispose);
  return client;
}

Future<AuthFailureCode?> _failureOf(Future<Object?> call) async {
  try {
    await call;
    return null;
  } on AuthFailure catch (f) {
    return f.code;
  }
}

void main() {
  group('sign-in', () {
    test('offline is a network failure, not an unknown one', () async {
      // GoTrue wraps a request that never left the device as a retryable
      // fetch error; it used to read as "could not complete".
      final client = _client(
        (_) async => throw const SocketException('no route to host'),
      );
      final auth = SupabaseAuthService(client);
      expect(
        await _failureOf(auth.signIn(email: 'a@b.io', password: 'x')),
        AuthFailureCode.network,
      );
    });

    test('a server error is not reported as offline', () async {
      final client = _client((_) async => http.Response('down', 503));
      final auth = SupabaseAuthService(client);
      expect(
        await _failureOf(auth.signIn(email: 'a@b.io', password: 'x')),
        AuthFailureCode.unknown,
      );
    });

    test('a wrong password is invalid credentials', () async {
      final client = _client(
        (_) async => http.Response(
          jsonEncode({
            'code': 'invalid_credentials',
            'msg': 'Invalid login credentials',
          }),
          400,
        ),
      );
      final auth = SupabaseAuthService(client);
      expect(
        await _failureOf(auth.signIn(email: 'a@b.io', password: 'x')),
        AuthFailureCode.invalidCredentials,
      );
    });

    test('a disabled (banned) account says so, not "wrong password"', () async {
      // Disabling an account bans it in Supabase Auth, which refuses the
      // sign-in with 400 user_banned.
      final client = _client(
        (_) async => http.Response(
          jsonEncode({'code': 'user_banned', 'msg': 'User is banned'}),
          400,
          headers: {'x-supabase-api-version': '2024-01-01'},
        ),
      );
      final auth = SupabaseAuthService(client);
      expect(
        await _failureOf(auth.signIn(email: 'a@b.io', password: 'x')),
        AuthFailureCode.accountDisabled,
      );
    });
  });

  group('the caller account', () {
    test('a my_status answer that is not an object is a failure', () async {
      final client = _client(
        (r) async => http.Response(
          '[]',
          200,
          request: r,
          headers: {'content-type': 'application/json'},
        ),
      );
      await client.auth.setInitialSession(_sessionJson());
      final auth = SupabaseAuthService(client);
      expect(await _failureOf(auth.fetchStatus()), AuthFailureCode.unknown);
    });

    test('a refresh token the server refused ends the session (sign out), '
        'it does not leave the user on a retry that cannot work', () async {
      final client = _client((r) async {
        if (r.url.path.endsWith('/token')) {
          return http.Response(
            jsonEncode({
              'code': 'refresh_token_not_found',
              'msg': 'Invalid Refresh Token',
            }),
            400,
          );
        }
        return http.Response('{}', 200);
      });
      await client.auth.setInitialSession(
        _sessionJson(expiresIn: const Duration(minutes: -5)),
      );
      final auth = SupabaseAuthService(client);
      expect(
        await _failureOf(auth.fetchStatus()),
        AuthFailureCode.sessionExpired,
      );
    });
  });

  group('a server that never answers', () {
    // A half-open connection: the request is sent, no answer ever comes.
    Future<http.Response> never(http.Request _) =>
        Completer<http.Response>().future;

    test('sign-in gives up as offline instead of spinning for good', () async {
      final auth = SupabaseAuthService(
        _client(never),
        timeout: const Duration(milliseconds: 50),
      );
      expect(
        await _failureOf(auth.signIn(email: 'a@b.io', password: 'x')),
        AuthFailureCode.network,
      );
    });

    test('loading the account at launch gives up as offline', () async {
      final client = _client(never);
      await client.auth.setInitialSession(_sessionJson());
      final auth = SupabaseAuthService(
        client,
        timeout: const Duration(milliseconds: 50),
      );
      expect(await _failureOf(auth.fetchAccount()), AuthFailureCode.network);
      expect(await _failureOf(auth.fetchStatus()), AuthFailureCode.network);
    });
  });

  group('the access token for the backend', () {
    test('a refresh that cannot reach the server is offline, not "no '
        'session" (which callers read as not allowed)', () async {
      final client = _client((r) async {
        if (r.url.path.endsWith('/token')) {
          throw const SocketException('offline');
        }
        return http.Response('{}', 200);
      });
      await client.auth.setInitialSession(
        _sessionJson(expiresIn: const Duration(seconds: 20)),
      );
      final auth = SupabaseAuthService(client);
      expect(
        await _failureOf(auth.freshAccessToken()),
        AuthFailureCode.network,
      );
      // What an admin action or the PDF preview then says.
      expect(
        describeError(const AuthFailure(AuthFailureCode.network)),
        contains('لا اتصال بالإنترنت'),
      );
    });

    test('a refresh the server refused is no token', () async {
      final client = _client((r) async {
        if (r.url.path.endsWith('/token')) {
          return http.Response(
            jsonEncode({'code': 'refresh_token_not_found', 'msg': 'gone'}),
            400,
            headers: {'x-supabase-api-version': '2024-01-01'},
          );
        }
        return http.Response('{}', 200);
      });
      await client.auth.setInitialSession(
        _sessionJson(expiresIn: const Duration(seconds: 20)),
      );
      expect(await SupabaseAuthService(client).freshAccessToken(), isNull);
    });
  });

  group('password change', () {
    test('a TLS failure is offline, not an unhandled exception', () async {
      final client = _client((_) async => http.Response('{}', 200));
      await client.auth.setInitialSession(_sessionJson());
      final auth = SupabaseAuthService(
        client,
        serviceUrl: 'https://pdf.test',
        httpClient: MockClient(
          (_) async => throw const HandshakeException('bad certificate'),
        ),
      );
      expect(
        await _failureOf(auth.changePassword('a-long-new-pass-9')),
        AuthFailureCode.network,
      );
    });

    test('a request that timed out is offline', () async {
      final client = _client((_) async => http.Response('{}', 200));
      await client.auth.setInitialSession(_sessionJson());
      final auth = SupabaseAuthService(
        client,
        serviceUrl: 'https://pdf.test',
        httpClient: MockClient((_) async => throw TimeoutException('slow')),
      );
      expect(
        await _failureOf(auth.changePassword('a-long-new-pass-9')),
        AuthFailureCode.network,
      );
    });

    test('a token refresh that cannot reach the server is offline, not an '
        'ended session', () async {
      var sent = false;
      final client = _client((r) async {
        if (r.url.path.endsWith('/token')) {
          throw const SocketException('offline');
        }
        return http.Response('{}', 200);
      });
      await client.auth.setInitialSession(
        _sessionJson(expiresIn: const Duration(seconds: 20)),
      );
      final auth = SupabaseAuthService(
        client,
        serviceUrl: 'https://pdf.test',
        httpClient: MockClient((_) async {
          sent = true;
          return http.Response('{}', 200);
        }),
      );
      expect(
        await _failureOf(auth.changePassword('a-long-new-pass-9')),
        AuthFailureCode.network,
      );
      expect(sent, isFalse);
    });

    test('a refresh the server refused is an ended session', () async {
      final client = _client((r) async {
        if (r.url.path.endsWith('/token')) {
          return http.Response(
            jsonEncode({'code': 'refresh_token_not_found', 'msg': 'gone'}),
            400,
            headers: {'x-supabase-api-version': '2024-01-01'},
          );
        }
        return http.Response('{}', 200);
      });
      await client.auth.setInitialSession(
        _sessionJson(expiresIn: const Duration(seconds: 20)),
      );
      final auth = SupabaseAuthService(
        client,
        serviceUrl: 'https://pdf.test',
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );
      expect(
        await _failureOf(auth.changePassword('a-long-new-pass-9')),
        AuthFailureCode.sessionExpired,
      );
    });

    test('a changed password ends every session on the server, so the '
        'device signs in again with it', () async {
      final signIns = <Map<String, Object?>>[];
      final client = _client((r) async {
        if (r.url.path.endsWith('/token') &&
            r.url.queryParameters['grant_type'] == 'password') {
          signIns.add(jsonDecode(r.body) as Map<String, Object?>);
          return http.Response(
            _sessionJson(refreshToken: 'refresh-2'),
            200,
            request: r,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('{}', 200);
      });
      await client.auth.setInitialSession(_sessionJson());
      final auth = SupabaseAuthService(
        client,
        serviceUrl: 'https://pdf.test',
        httpClient: MockClient((_) async => http.Response('{"ok":true}', 200)),
      );
      await auth.changePassword('a-long-new-pass-9');
      expect(signIns, [containsPair('password', 'a-long-new-pass-9')]);
      expect(signIns.single['email'], 'lina@clinic.io');
      expect(client.auth.currentSession?.refreshToken, 'refresh-2');
      expect(auth.currentUserId, 'u-diet');
    });

    test('when signing in again fails, the device signs out with the '
        'reason, instead of keeping a session the server ended', () async {
      final client = _client((r) async {
        if (r.url.path.endsWith('/token')) {
          throw const SocketException('offline');
        }
        return http.Response('{}', 200);
      });
      await client.auth.setInitialSession(_sessionJson());
      final auth = SupabaseAuthService(
        client,
        serviceUrl: 'https://pdf.test',
        httpClient: MockClient((_) async => http.Response('{"ok":true}', 200)),
      );
      await auth.changePassword('a-long-new-pass-9');
      expect(auth.currentUserId, isNull);
      expect(auth.takeSignOutReason(), SignOutReason.sessionExpired);
    });

    test(
      'a service URL with a trailing slash still reaches the route',
      () async {
        final paths = <String>[];
        final client = _client((_) async => http.Response('{}', 200));
        await client.auth.setInitialSession(_sessionJson());
        final auth = SupabaseAuthService(
          client,
          serviceUrl: 'https://pdf.test/',
          httpClient: MockClient((r) async {
            paths.add(r.url.path);
            return http.Response('{"ok":true}', 200);
          }),
        );
        await auth.changePassword('a-long-new-pass-9');
        expect(paths, ['/account/password']);
      },
    );

    test('a voluntary change sends the current password; the forced one '
        'does not', () async {
      final bodies = <Map<String, Object?>>[];
      final client = _client((r) async {
        if (r.url.path.endsWith('/token')) {
          return http.Response(
            _sessionJson(),
            200,
            request: r,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('{}', 200);
      });
      await client.auth.setInitialSession(_sessionJson());
      final auth = SupabaseAuthService(
        client,
        serviceUrl: 'https://pdf.test',
        httpClient: MockClient((r) async {
          bodies.add(jsonDecode(r.body) as Map<String, Object?>);
          return http.Response('{"ok":true}', 200);
        }),
      );
      await auth.changePassword(
        'a-long-new-pass-9',
        currentPassword: 'correct-horse-9',
      );
      await auth.changePassword('a-long-new-pass-8');
      expect(bodies, [
        {
          'new_password': 'a-long-new-pass-9',
          'current_password': 'correct-horse-9',
        },
        {'new_password': 'a-long-new-pass-8'},
      ]);
    });

    test('a wrong current password is its own failure', () async {
      final client = _client((_) async => http.Response('{}', 200));
      await client.auth.setInitialSession(_sessionJson());
      final auth = SupabaseAuthService(
        client,
        serviceUrl: 'https://pdf.test',
        httpClient: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'detail': {'code': 'current_password_wrong', 'message': 'wrong'},
            }),
            403,
          ),
        ),
      );
      expect(
        await _failureOf(
          auth.changePassword('a-long-new-pass-9', currentPassword: 'nope'),
        ),
        AuthFailureCode.currentPasswordWrong,
      );
      expect(
        failureForPasswordResponse(
          403,
          '{"detail":{"code":"current_password_wrong","message":"x"}}',
        ),
        AuthFailureCode.currentPasswordWrong,
      );
    });

    test('an http service is refused before any token is sent', () async {
      var sent = false;
      final client = _client((_) async => http.Response('{}', 200));
      await client.auth.setInitialSession(_sessionJson());
      final auth = SupabaseAuthService(
        client,
        serviceUrl: 'http://pdf.test',
        httpClient: MockClient((_) async {
          sent = true;
          return http.Response('{}', 200);
        }),
      );
      expect(
        await _failureOf(auth.changePassword('a-long-new-pass-9')),
        AuthFailureCode.serviceNotConfigured,
      );
      expect(sent, isFalse);
    });
  });

  test('sign-out offline still forgets the session on the device', () async {
    final client = _client((r) async {
      if (r.url.path.endsWith('/logout')) {
        throw const SocketException('offline');
      }
      return http.Response('{}', 200);
    });
    await client.auth.setInitialSession(_sessionJson());
    final auth = SupabaseAuthService(client);
    expect(auth.currentUserId, 'u-diet');
    await auth.signOut(reason: SignOutReason.sessionExpired);
    expect(auth.currentUserId, isNull);
    expect(auth.takeSignOutReason(), SignOutReason.sessionExpired);
  });

  test('password answers that are not JSON fall back on the status', () {
    expect(
      failureForPasswordResponse(422, '<html>bad gateway</html>'),
      AuthFailureCode.weakPassword,
    );
    expect(failureForPasswordResponse(422, '[]'), AuthFailureCode.weakPassword);
    expect(
      failureForPasswordResponse(422, '{"detail":"text"}'),
      AuthFailureCode.weakPassword,
    );
    expect(failureForPasswordResponse(502, ''), AuthFailureCode.unknown);
  });

  test('a banned user is a disabled account whatever the status', () {
    expect(
      failureForAuthException('400', 'user_banned'),
      AuthFailureCode.accountDisabled,
    );
    expect(
      failureForAuthException('403', 'user_banned'),
      AuthFailureCode.accountDisabled,
    );
  });
}
