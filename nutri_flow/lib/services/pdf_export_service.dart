import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:nutri_flow/config/env.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PdfServiceNotConfiguredException implements Exception {}

/// Why a PDF could not be made, as the user can act on it.
enum PdfExportFailureCode {
  /// The service could not be reached (no connection, dropped, TLS).
  network,

  /// The service, or a gateway in front of it, did not answer in time.
  timeout,

  /// No such plan, or not this caller's (the service does not tell which).
  notFound,

  /// The service did not accept the sign-in (401).
  notSignedIn,

  /// Refused for a reason that is not one of the database gate's.
  forbidden,

  /// The plan is larger than the service renders (413 plan_too_large).
  tooLarge,

  /// Another export of this account is still running (429
  /// export_in_progress).
  alreadyExporting,

  /// The service is up but cannot serve now: rendering failed, the
  /// database or the access check is down, or too many requests.
  serviceUnavailable,

  /// Anything else, including a 200 that is not a PDF.
  unknown,
}

/// A failed export. Carries the code and the HTTP status only: the
/// response body is server text and never reaches the user. The widget
/// layer words it (`PdfExportFailureMessage` in `lib/l10n/app_failures.dart`).
class PdfExportFailure implements Exception {
  const PdfExportFailure(this.code, {this.statusCode});

  final PdfExportFailureCode code;

  /// The HTTP status, when the service answered.
  final int? statusCode;

  /// Whether trying again as is can succeed. A missing plan or a refusal
  /// stays so until something else changes.
  bool get canRetry => switch (code) {
    PdfExportFailureCode.notFound ||
    PdfExportFailureCode.forbidden ||
    PdfExportFailureCode.notSignedIn => false,
    _ => true,
  };

  // Names the code in English words (network, timeout) on purpose: the
  // shared error text recognises those, and nothing from the server is in it.
  @override
  String toString() =>
      'PdfExportFailure(${code.name}'
      '${statusCode == null ? '' : ', $statusCode'})';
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
  /// Every other failure is a [PdfExportFailure], except the database
  /// gate's refusal (expired subscription, disabled account, password
  /// change pending): that comes back as the [PostgrestException] a direct
  /// read would raise, so the error text and the session recheck treat it
  /// alike.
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
    final http.Response response;
    try {
      response = await post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          if (accessToken != null) 'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode({'plan_id': planId}),
      ).timeout(timeout);
    } on TimeoutException {
      throw const PdfExportFailure(PdfExportFailureCode.timeout);
    } on http.ClientException catch (e) {
      debugLog('pdf export: connection failed: ${e.runtimeType}');
      throw const PdfExportFailure(PdfExportFailureCode.network);
    } on IOException catch (e) {
      // TLS and socket errors the client does not wrap.
      debugLog('pdf export: connection failed: ${e.runtimeType}');
      throw const PdfExportFailure(PdfExportFailureCode.network);
    }
    final status = response.statusCode;
    if (status == 200) {
      final bytes = response.bodyBytes;
      if (!_isPdf(bytes)) {
        // A captive portal or a proxy page answers 200 too.
        debugLog('pdf export: 200 without a PDF (${bytes.length} bytes)');
        throw const PdfExportFailure(
          PdfExportFailureCode.unknown,
          statusCode: 200,
        );
      }
      return bytes;
    }
    final gate = gateRefusalOf(status, response.body);
    if (gate != null) throw gate;
    debugLog('pdf export: status $status');
    throw PdfExportFailure(
      _codeFor(status, _errorCode(response.body)),
      statusCode: status,
    );
  }

  /// The `detail.code` of a JSON error body, or null.
  static String? _errorCode(String body) {
    try {
      if (jsonDecode(body) case {'detail': {'code': final String code}}) {
        return code;
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  static PdfExportFailureCode _codeFor(int status, String? code) =>
      switch (status) {
        413 => PdfExportFailureCode.tooLarge,
        429 when code == 'export_in_progress' =>
          PdfExportFailureCode.alreadyExporting,
        401 => PdfExportFailureCode.notSignedIn,
        402 || 403 => PdfExportFailureCode.forbidden,
        404 => PdfExportFailureCode.notFound,
        408 || 504 => PdfExportFailureCode.timeout,
        429 || 502 || 503 => PdfExportFailureCode.serviceUnavailable,
        _ => PdfExportFailureCode.unknown,
      };

  /// Every PDF starts with `%PDF-`.
  static bool _isPdf(Uint8List bytes) =>
      bytes.length >= 5 &&
      bytes[0] == 0x25 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x44 &&
      bytes[3] == 0x46 &&
      bytes[4] == 0x2D;
}

/// Codes the service's own error handler gives a 401/403, which are not
/// the database gate's.
const _plainRefusals = {'forbidden', 'not_authenticated'};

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
  if (json case {
    'detail': {'code': final String code},
  } when !_plainRefusals.contains(code)) {
    final message = switch (json) {
      {'detail': {'message': final String m}} => m,
      _ => code,
    };
    return PostgrestException(message: message, code: code);
  }
  return null;
}
