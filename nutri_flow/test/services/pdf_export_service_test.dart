import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nutri_flow/l10n/app_failures.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/pdf_export_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _base = 'https://pdf.example.test';

PdfExportService _service(
  Future<http.Response> Function(http.Request) handler, {
  Duration timeout = PdfExportService.defaultTimeout,
}) => PdfExportService(
  client: MockClient(handler),
  baseUrl: _base,
  timeout: timeout,
);

final AppLocalizations _ar = lookupAppLocalizations(const Locale('ar'));

void main() {
  test('a build without a secure service URL is reported as unavailable', () {
    final service = PdfExportService(
      client: MockClient((_) async => http.Response('', 200)),
      baseUrl: 'http://pdf.example.test',
    );
    expect(
      service.generatePlanPdf('plan-1'),
      throwsA(isA<PdfServiceNotConfiguredException>()),
    );
  });

  test('sends the plan and the token, returns the PDF bytes', () async {
    late http.Request sent;
    final service = _service((request) async {
      sent = request;
      return http.Response.bytes(utf8.encode('%PDF-1.7'), 200);
    });

    final bytes = await service.generatePlanPdf('plan-1', accessToken: 'tok');

    expect(utf8.decode(bytes), '%PDF-1.7');
    expect(sent.url.toString(), '$_base/generate-plan-pdf');
    expect(sent.headers['Authorization'], 'Bearer tok');
    expect(jsonDecode(sent.body), {'plan_id': 'plan-1'});
  });

  test('a gate refusal comes back as the gate code a read would raise', () {
    final service = _service(
      (_) async => http.Response(
        jsonEncode({
          'detail': {'code': 'subscription_expired', 'message': 'انتهى'},
        }),
        402,
        headers: {'content-type': 'application/json'},
      ),
    );
    expect(
      service.generatePlanPdf('plan-1'),
      throwsA(
        isA<PostgrestException>()
            .having((e) => e.code, 'code', 'subscription_expired')
            .having((e) => e.message, 'message', 'انتهى'),
      ),
    );
  });

  Future<Object?> failureFor(
    Future<http.Response> Function(http.Request) handler,
  ) async {
    try {
      await _service(handler).generatePlanPdf('plan-1');
    } on Exception catch (e) {
      return e;
    }
    return null;
  }

  http.Response shaped(int status, String code, [String message = 'نص']) =>
      http.Response(
        jsonEncode({
          'detail': {'code': code, 'message': message},
        }),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  group('each failure becomes a typed failure, never the server text', () {
    final cases = <String, (http.Response, PdfExportFailureCode)>{
      '404 plan_not_found': (
        shaped(404, 'plan_not_found'),
        PdfExportFailureCode.notFound,
      ),
      '401 not_authenticated': (
        shaped(401, 'not_authenticated'),
        PdfExportFailureCode.notSignedIn,
      ),
      '403 that is not a gate answer': (
        http.Response('<html>', 403),
        PdfExportFailureCode.forbidden,
      ),
      '403 forbidden from the framework': (
        shaped(403, 'forbidden'),
        PdfExportFailureCode.forbidden,
      ),
      '429 rate_limited': (
        shaped(429, 'rate_limited'),
        PdfExportFailureCode.serviceUnavailable,
      ),
      '429 export_in_progress: an export of this account is running': (
        shaped(429, 'export_in_progress'),
        PdfExportFailureCode.alreadyExporting,
      ),
      '413 plan_too_large': (
        shaped(413, 'plan_too_large'),
        PdfExportFailureCode.tooLarge,
      ),
      '504 pdf_render_timeout': (
        shaped(504, 'pdf_render_timeout'),
        PdfExportFailureCode.timeout,
      ),
      '502 access_check_failed': (
        shaped(502, 'access_check_failed'),
        PdfExportFailureCode.serviceUnavailable,
      ),
      '503 pdf_render_failed': (
        shaped(503, 'pdf_render_failed'),
        PdfExportFailureCode.serviceUnavailable,
      ),
      '503 from a proxy, not JSON': (
        http.Response('Traceback: secret internals', 503),
        PdfExportFailureCode.serviceUnavailable,
      ),
      '504 gateway timeout': (
        http.Response('', 504),
        PdfExportFailureCode.timeout,
      ),
      '500 internal_error': (
        shaped(500, 'internal_error'),
        PdfExportFailureCode.unknown,
      ),
      '422 invalid_request': (
        shaped(422, 'invalid_request'),
        PdfExportFailureCode.unknown,
      ),
    };
    for (final MapEntry(key: name, value: (response, code)) in cases.entries) {
      test(name, () async {
        final failure = await failureFor((_) async => response);
        expect(
          failure,
          isA<PdfExportFailure>()
              .having((f) => f.code, 'code', code)
              .having((f) => f.statusCode, 'statusCode', response.statusCode)
              .having((f) => '$f', 'text', isNot(contains('Traceback')))
              .having((f) => '$f', 'text', isNot(contains('نص')))
              .having((f) => f.message(_ar), 'message', isNotEmpty)
              .having((f) => f.message(_ar), 'message', isNot(contains('نص'))),
        );
      });
    }
  });

  test('a connection that drops is a network failure', () async {
    final failure = await failureFor(
      (_) async => throw http.ClientException('Connection reset by peer'),
    );
    expect(
      failure,
      isA<PdfExportFailure>()
          .having((f) => f.code, 'code', PdfExportFailureCode.network)
          .having((f) => '$f', 'text', isNot(contains('reset'))),
    );
  });

  test('a TLS failure the client does not wrap is a network failure', () async {
    final failure = await failureFor(
      (_) async => throw const HandshakeException('certificate expired'),
    );
    expect(
      failure,
      isA<PdfExportFailure>().having(
        (f) => f.code,
        'code',
        PdfExportFailureCode.network,
      ),
    );
  });

  test('a service that never answers times out', () async {
    final service = _service(
      (_) => Completer<http.Response>().future,
      timeout: const Duration(milliseconds: 10),
    );
    await expectLater(
      service.generatePlanPdf('plan-1'),
      throwsA(
        isA<PdfExportFailure>().having(
          (f) => f.code,
          'code',
          PdfExportFailureCode.timeout,
        ),
      ),
    );
  });

  test('a 200 that is not a PDF (a captive portal, an empty body) is a '
      'failure, not a blank preview', () async {
    for (final body in ['<html>Sign in to Wi-Fi</html>', '']) {
      final failure = await failureFor((_) async => http.Response(body, 200));
      expect(
        failure,
        isA<PdfExportFailure>().having(
          (f) => f.code,
          'code',
          PdfExportFailureCode.unknown,
        ),
        reason: 'body: "$body"',
      );
    }
  });

  test('every failure has its own Arabic sentence', () {
    final messages = {
      for (final code in PdfExportFailureCode.values)
        PdfExportFailure(code).message(_ar),
    };
    expect(messages, hasLength(PdfExportFailureCode.values.length));
    for (final m in messages) {
      expect(m, matches(RegExp('[؀-ۿ]')));
    }
  });
}
