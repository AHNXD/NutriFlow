import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A real SupabaseClient whose requests go to [answer] instead of a server.
({SupabaseClient client, List<http.Request> requests}) fakeSupabase(
  http.Response Function(http.Request request) answer,
) {
  final requests = <http.Request>[];
  final client = SupabaseClient(
    'http://supabase.test',
    'anon',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
    httpClient: MockClient((request) async {
      requests.add(request);
      final r = answer(request);
      return http.Response.bytes(
        r.bodyBytes,
        r.statusCode,
        headers: r.headers,
        request: request,
      );
    }),
  );
  addTearDown(client.dispose);
  return (client: client, requests: requests);
}

http.Response json(Object? body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// [rows] answered the way PostgREST pages a table: from the request's
/// `offset`, at most its `limit` and never more than [maxRows] (Supabase's
/// max-rows) in one answer.
http.Response pagedRows(
  http.Request request,
  List<Map<String, Object?>> rows, {
  int maxRows = 1000,
}) {
  final query = request.url.queryParameters;
  final offset = int.tryParse(query['offset'] ?? '') ?? 0;
  final limit = int.tryParse(query['limit'] ?? '') ?? maxRows;
  final start = offset.clamp(0, rows.length);
  final end = (offset + (limit < maxRows ? limit : maxRows)).clamp(
    start,
    rows.length,
  );
  return json(rows.sublist(start, end));
}

/// Signs [client] in as [uid] without a server round trip (the session's
/// token is not a JWT, so it never counts as expired).
Future<void> signInAs(SupabaseClient client, String uid) async {
  await client.auth.recoverSession(
    jsonEncode({
      'access_token': 'token-$uid',
      'token_type': 'bearer',
      'refresh_token': 'refresh-$uid',
      'user': {
        'id': uid,
        'aud': 'authenticated',
        'app_metadata': <String, Object?>{},
        'user_metadata': <String, Object?>{},
        'created_at': '2026-01-01T00:00:00Z',
      },
    }),
  );
}
