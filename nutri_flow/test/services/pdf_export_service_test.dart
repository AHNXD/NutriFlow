import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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

  test('any other failure carries the status, never the server text', () {
    final service = _service(
      (_) async => http.Response('Traceback: secret internals', 503),
    );
    expect(
      service.generatePlanPdf('plan-1'),
      throwsA(
        isA<PdfServiceException>()
            .having((e) => e.statusCode, 'statusCode', 503)
            .having((e) => '$e', 'text', isNot(contains('Traceback'))),
      ),
    );
  });

  test('a 403 that is not a gate answer is a plain service failure', () {
    final service = _service((_) async => http.Response('<html>', 403));
    expect(
      service.generatePlanPdf('plan-1'),
      throwsA(isA<PdfServiceException>()),
    );
  });

  test('a service that never answers times out', () {
    final service = _service(
      (_) => Completer<http.Response>().future,
      timeout: const Duration(milliseconds: 10),
    );
    expect(service.generatePlanPdf('plan-1'), throwsA(isA<TimeoutException>()));
  });
}
