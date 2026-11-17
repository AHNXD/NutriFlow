import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_preview_providers.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_preview_screen.dart';
import 'package:nutri_flow/widgets/buttons.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart';

/// Renders until told the service has gone away.
class _PdfGoesOffline extends FakePdfExportService {
  _PdfGoesOffline() : super(const FakeBehaviour());

  bool offline = false;

  @override
  Future<Uint8List> generatePlanPdf(
    String planId, {
    String? accessToken,
  }) async {
    if (offline) throw Exception('SocketException: Failed host lookup');
    return await super.generatePlanPdf(planId, accessToken: accessToken);
  }
}

InkButton _shareButton(WidgetTester tester) => tester.widget<InkButton>(
  find.ancestor(
    of: find.text('مشاركة الملف'),
    matching: find.byType(InkButton),
  ),
);

void main() {
  setUpAll(loadInkFonts);

  testWidgets('a design change whose render fails says so and does not '
      'offer the old file for sharing', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    final pdf = _PdfGoesOffline();
    await tester.pumpWidget(
      inkApp(
        home: const PdfPreviewScreen(planId: samplePlanId),
        overrides: [pdfExportServiceProvider.overrideWithValue(pdf)],
      ),
    );
    await settleInk(tester);
    expect(_shareButton(tester).onPressed, isNotNull);

    pdf.offline = true;
    await tester.tap(find.text('التصميم'));
    await settleInk(tester);
    await tester.tap(find.text('مجلة'));
    await settleInk(tester);
    await tester.tap(find.text('تم'));
    await settleInk(tester);

    expect(find.text('تعذّر تجهيز الملف'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^الصفحة 1 من')), findsNothing);
    expect(_shareButton(tester).onPressed, isNull);

    pdf.offline = false;
    await tester.tap(find.text('إعادة المحاولة'));
    await settleInk(tester);
    expect(find.text('تعذّر تجهيز الملف'), findsNothing);
    expect(_shareButton(tester).onPressed, isNotNull);
  });

  testWidgets('a first render that failed does not claim to be preparing', (
    tester,
  ) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(
        home: const PdfPreviewScreen(planId: samplePlanId),
        fakes: const FakeBehaviour(pdfFails: true),
      ),
    );
    await settleInk(tester);

    expect(find.text('تعذّر تجهيز الملف'), findsOneWidget);
    expect(find.text('جارٍ التجهيز…'), findsNothing);
  });
}
