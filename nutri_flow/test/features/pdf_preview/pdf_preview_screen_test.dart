import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_preview_providers.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_preview_screen.dart';
import 'package:nutri_flow/services/pdf_export_service.dart';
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

/// Always fails the same way.
class _PdfFails extends FakePdfExportService {
  _PdfFails(this.failure) : super(const FakeBehaviour());

  final PdfExportFailure failure;

  @override
  Future<Uint8List> generatePlanPdf(
    String planId, {
    String? accessToken,
  }) async => throw failure;
}

/// The plan's own record fails to load until told otherwise.
class _PlanGoesOffline extends FakePlanRepository {
  _PlanGoesOffline() : super(const FakeBehaviour());

  bool offline = true;

  @override
  Future<Plan> fetchPlanById(String id) async {
    if (offline) throw Exception('SocketException: Failed host lookup');
    return await super.fetchPlanById(id);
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

  testWidgets('a plan the service cannot find says so, without a retry '
      'that cannot help', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(
        home: const PdfPreviewScreen(planId: samplePlanId),
        overrides: [
          pdfExportServiceProvider.overrideWithValue(
            _PdfFails(
              const PdfExportFailure(
                PdfExportFailureCode.notFound,
                statusCode: 404,
              ),
            ),
          ),
        ],
      ),
    );
    await settleInk(tester);

    expect(
      find.text(const PdfExportFailure(PdfExportFailureCode.notFound).message),
      findsOneWidget,
    );
    expect(find.text('إعادة المحاولة'), findsNothing);
    expect(find.text('جارٍ التجهيز…'), findsNothing);
    expect(_shareButton(tester).onPressed, isNull);
  });

  testWidgets('a service that is down says it is unavailable, and offers '
      'a retry', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(
        home: const PdfPreviewScreen(planId: samplePlanId),
        overrides: [
          pdfExportServiceProvider.overrideWithValue(
            _PdfFails(
              const PdfExportFailure(
                PdfExportFailureCode.serviceUnavailable,
                statusCode: 503,
              ),
            ),
          ),
        ],
      ),
    );
    await settleInk(tester);

    expect(
      find.text(
        const PdfExportFailure(PdfExportFailureCode.serviceUnavailable).message,
      ),
      findsOneWidget,
    );
    expect(find.text('إعادة المحاولة'), findsOneWidget);
  });

  testWidgets('a plan record that failed to load says so and loads again '
      'on retry', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    final repo = _PlanGoesOffline();
    await tester.pumpWidget(
      inkApp(
        home: const PdfPreviewScreen(planId: samplePlanId),
        overrides: [planRepositoryProvider.overrideWithValue(repo)],
      ),
    );
    await settleInk(tester);

    expect(find.text('تعذّر تحميل بيانات الخطة'), findsOneWidget);

    repo.offline = false;
    await tester.tap(find.text('إعادة المحاولة'));
    await settleInk(tester);

    expect(find.text('تعذّر تحميل بيانات الخطة'), findsNothing);
    expect(find.text('سارة أحمد'), findsOneWidget);
  });

  testWidgets('sharing while the plan record is missing does not send a '
      'title with a dangling dash', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    final tmp = Directory.systemTemp.createTempSync('nutriflow-share');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final messenger = tester.binding.defaultBinaryMessenger;
    const paths = MethodChannel('plugins.flutter.io/path_provider');
    const share = MethodChannel('dev.fluttercommunity.plus/share');
    final shared = <Map<Object?, Object?>>[];
    messenger
      ..setMockMethodCallHandler(paths, (_) async => tmp.path)
      ..setMockMethodCallHandler(share, (call) async {
        shared.add(call.arguments as Map<Object?, Object?>);
        return 'dev.fluttercommunity.plus/share/unavailable';
      });
    addTearDown(() {
      messenger
        ..setMockMethodCallHandler(paths, null)
        ..setMockMethodCallHandler(share, null);
    });

    await tester.pumpWidget(
      inkApp(
        home: const PdfPreviewScreen(planId: samplePlanId),
        overrides: [
          planRepositoryProvider.overrideWithValue(_PlanGoesOffline()),
        ],
      ),
    );
    await settleInk(tester);
    await tester.runAsync(() async {
      await tester.tap(find.text('مشاركة الملف'));
      for (var i = 0; i < 20 && shared.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await settleInk(tester);

    expect(shared, hasLength(1));
    expect(shared.single['text'], 'الخطة الغذائية');
  });
}
