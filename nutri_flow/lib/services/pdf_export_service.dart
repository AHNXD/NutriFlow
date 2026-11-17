import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:nutri_flow/config/env.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PdfServiceNotConfiguredException implements Exception {}

/// The PDF service answered, but not with a PDF. Carries only the status:
/// the response body is server text and never reaches the user.
class PdfServiceException implements Exception {
  const PdfServiceException(this.statusCode);

  final int statusCode;

  @override
  String toString() => 'PdfServiceException($statusCode)';
}

class PdfExportService {
  /// [client], [baseUrl] and [timeout] are for tests; the app uses the
  /// defaults (the `PDF_SERVICE_URL` it was built with).
  PdfExportService({
    http.Client? client,
    String? baseUrl,
    this.timeout = defaultTimeout,
  }) : _client = client,
       _baseUrl = baseUrl ?? Env.pdfServiceUrl;

  /// Long enough for the first PDF of the day on a cold server (about a
  /// minute), short enough that a dead connection does not spin forever.
  static const defaultTimeout = Duration(seconds: 120);

  final http.Client? _client;
  final String _baseUrl;
  final Duration timeout;

  /// Calls the FastAPI PDF service (spec §6: `POST /generate-plan-pdf`) and
  /// returns the raw PDF bytes. Throws [PdfServiceNotConfiguredException] if
  /// the app wasn't built with `--dart-define=PDF_SERVICE_URL=...`.
  ///
  /// Failures are retryable errors for the caller to surface: a
  /// [TimeoutException] or [http.ClientException] when the service cannot
  /// be reached in time, a [PostgrestException] carrying the gate code when
  /// the account gate refused the caller (so the session rechecks, as for
  /// any other refused request), and [PdfServiceException] for any other
  /// non-200 answer.
  ///
  /// [accessToken], when the user is signed in, lets the service
  /// check that this caller may see the plan.
  Future<Uint8List> generatePlanPdf(
    String planId, {
    String? accessToken,
  }) async {
    if (!Env.isServiceUrlSecure(_baseUrl)) {
      throw PdfServiceNotConfiguredException();
    }
    final uri = Uri.parse('$_baseUrl/generate-plan-pdf');
    final post = _client?.post ?? http.post;
    final response = await post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        if (accessToken != null) 'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({'plan_id': planId}),
    ).timeout(timeout);
    if (response.statusCode != 200) {
      throw gateRefusalOf(response.statusCode, response.body) ??
          PdfServiceException(response.statusCode);
    }
    return response.bodyBytes;
  }
}

/// The service forwards the database gate's refusal (disabled account,
/// expired subscription, password change pending) as
/// `{"detail": {"code": ..., "message": ...}}` with status 402 or 403.
/// Returned as the same exception a direct database read would raise, so
/// the error text and the session recheck treat it alike.
PostgrestException? gateRefusalOf(int statusCode, String body) {
  if (statusCode != 402 && statusCode != 403) return null;
  final Object? json;
  try {
    json = jsonDecode(body);
  } on FormatException {
    return null;
  }
  if (json case {'detail': {'code': final String code}}) {
    final message = switch (json) {
      {'detail': {'message': final String m}} => m,
      _ => code,
    };
    return PostgrestException(message: message, code: code);
  }
  return null;
}
