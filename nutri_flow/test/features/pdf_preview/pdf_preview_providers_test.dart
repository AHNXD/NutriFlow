import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_preview_providers.dart';
import 'package:nutri_flow/services/pdf_export_service.dart';

/// Every request waits until the test answers it, in any order.
class _HeldPdfService extends PdfExportService {
  final requests = <Completer<Uint8List>>[];

  @override
  Future<Uint8List> generatePlanPdf(String planId, {String? accessToken}) {
    final request = Completer<Uint8List>();
    requests.add(request);
    return request.future;
  }
}

/// One "page" per PDF: the PDF's own bytes, so tests can tell them apart.
class _EchoRasterizer implements PdfPageRasterizer {
  @override
  Future<List<Uint8List>> pages(Uint8List pdf) async => [pdf];
}

Uint8List _pdf(String text) => Uint8List.fromList(utf8.encode(text));

const _planId = 'plan-1';

void main() {
  late _HeldPdfService service;
  late ProviderContainer container;

  setUp(() {
    service = _HeldPdfService();
    container = ProviderContainer(
      overrides: [
        pdfExportServiceProvider.overrideWithValue(service),
        pdfAccessTokenProvider.overrideWithValue(() async => null),
        pdfRasterizerProvider.overrideWithValue(_EchoRasterizer()),
      ],
    );
    addTearDown(container.dispose);
  });

  String? shown() {
    final bytes = container.read(pdfPreviewProvider(_planId)).valueOrNull;
    return bytes == null ? null : utf8.decode(bytes.bytes);
  }

  test('a style change during the first render is the one that shows, '
      'even when the first render answers last', () async {
    container.listen(pdfPreviewProvider(_planId), (_, _) {});
    await pumpEventQueue();
    expect(service.requests, hasLength(1));

    container.read(pdfPreviewProvider(_planId).notifier).regenerate();
    await container.pump();
    await pumpEventQueue();
    expect(service.requests, hasLength(2));

    service.requests[1].complete(_pdf('new design'));
    await pumpEventQueue();
    service.requests[0].complete(_pdf('old design'));
    await pumpEventQueue();

    expect(shown(), 'new design');
  });

  test('quick style changes: the last one wins', () async {
    container.listen(pdfPreviewProvider(_planId), (_, _) {});
    await pumpEventQueue();
    service.requests[0].complete(_pdf('first'));
    await pumpEventQueue();

    container.read(pdfPreviewProvider(_planId).notifier).regenerate();
    await container.pump();
    await pumpEventQueue();
    container.read(pdfPreviewProvider(_planId).notifier).regenerate();
    await container.pump();
    await pumpEventQueue();
    expect(service.requests, hasLength(3));
    expect(shown(), 'first', reason: 'old pages stay while rebuilding');

    service.requests[2].complete(_pdf('latest'));
    await pumpEventQueue();
    service.requests[1].complete(_pdf('stale'));
    await pumpEventQueue();

    expect(shown(), 'latest');
  });

  test('a style saved after the preview closed sends no request and '
      'leaves a reopened preview alone', () async {
    final first = container.listen(pdfPreviewProvider(_planId), (_, _) {});
    await pumpEventQueue();
    final closed = container.read(pdfPreviewProvider(_planId).notifier);
    service.requests[0].complete(_pdf('first'));
    first.close();
    await container.pump();
    await pumpEventQueue();

    container.listen(pdfPreviewProvider(_planId), (_, _) {});
    await pumpEventQueue();
    expect(service.requests, hasLength(2));

    closed.regenerate();
    await container.pump();
    await pumpEventQueue();
    expect(service.requests, hasLength(2), reason: 'no render for nobody');

    service.requests[1].complete(_pdf('reopened'));
    await pumpEventQueue();
    expect(shown(), 'reopened');
  });
}
