import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_preview_providers.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_preview_screen.dart';
import 'package:nutri_flow/l10n/app_failures.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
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

/// A long plan: many pages of the fixture image.
class _ManyPages implements PdfPageRasterizer {
  const _ManyPages(this.count);

  final int count;

  @override
  Future<List<Uint8List>> pages(Uint8List pdf) async {
    final page = File('test/fixtures/pdf_page.png').readAsBytesSync();
    return List.filled(count, page);
  }
}

/// Mocks path_provider (pointing at a fresh folder) and the share sheet,
/// which answers [shareAnswer]. Returns the folder and what was shared.
(Directory, List<Map<Object?, Object?>>) _mockShare(
  WidgetTester tester, {
  String shareAnswer = 'dev.fluttercommunity.plus/share/unavailable',
  bool paths = true,
}) {
  final tmp = Directory.systemTemp.createTempSync('nutriflow-share-test');
  addTearDown(() => tmp.deleteSync(recursive: true));
  final messenger = tester.binding.defaultBinaryMessenger;
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  const share = MethodChannel('dev.fluttercommunity.plus/share');
  final shared = <Map<Object?, Object?>>[];
  if (paths) {
    messenger.setMockMethodCallHandler(pathChannel, (_) async => tmp.path);
  }
  messenger.setMockMethodCallHandler(share, (call) async {
    final args = call.arguments as Map<Object?, Object?>;
    // What the receiving app would see when it reads the file.
    args['existed'] = [
      for (final p in args['paths']! as List<Object?>) File('$p').existsSync(),
    ];
    shared.add(args);
    return shareAnswer;
  });
  addTearDown(() {
    messenger
      ..setMockMethodCallHandler(pathChannel, null)
      ..setMockMethodCallHandler(share, null);
  });
  return (tmp, shared);
}

Future<void> _tapShare(
  WidgetTester tester,
  List<Map<Object?, Object?>> shared,
) async {
  await tester.runAsync(() async {
    await tester.tap(find.text('مشاركة الملف'));
    for (var i = 0; i < 20 && shared.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    // The clean-up after the sheet answers.
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
  await settleInk(tester);
}

List<String> _pdfsUnder(Directory dir) => [
  for (final e in dir.listSync(recursive: true))
    if (e is File && e.path.endsWith('.pdf')) e.path,
];

InkButton _shareButton(WidgetTester tester) => tester.widget<InkButton>(
  find.ancestor(
    of: find.text('مشاركة الملف'),
    matching: find.byType(InkButton),
  ),
);

final AppLocalizations _ar = lookupAppLocalizations(const Locale('ar'));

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
    await tester.tap(find.text(_ar.pdfGenerate));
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
      find.text(
        const PdfExportFailure(PdfExportFailureCode.notFound).message(_ar),
      ),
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
        const PdfExportFailure(
          PdfExportFailureCode.serviceUnavailable,
        ).message(_ar),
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

  testWidgets('the shared copy is written to the app’s own folder and '
      'removed when the share sheet is dismissed', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    final (tmp, shared) = _mockShare(tester, shareAnswer: '');
    await tester.pumpWidget(
      inkApp(home: const PdfPreviewScreen(planId: samplePlanId)),
    );
    await settleInk(tester);

    await _tapShare(tester, shared);

    expect(shared, hasLength(1));
    final path = (shared.single['paths']! as List<Object?>).single! as String;
    expect(path, startsWith('${tmp.path}/nutriflow-share/'));
    expect(shared.single['existed'], [true]);
    expect(_pdfsUnder(tmp), isEmpty);
  });

  testWidgets('a second share leaves only its own copy behind', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    final (tmp, shared) = _mockShare(tester);
    // A copy an earlier version left loose in the temporary folder.
    File('${tmp.path}/nutriflow-old-plan.pdf').writeAsStringSync('%PDF-1');
    await tester.pumpWidget(
      inkApp(home: const PdfPreviewScreen(planId: samplePlanId)),
    );
    await settleInk(tester);

    await _tapShare(tester, shared);
    shared.clear();
    await _tapShare(tester, shared);

    expect(_pdfsUnder(tmp), hasLength(1));
  });

  testWidgets('a share that cannot reach the device’s files does not '
      'blame the server', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    // No path_provider: what the web build and a broken plugin look like.
    final (_, shared) = _mockShare(tester, paths: false);
    await tester.pumpWidget(
      inkApp(home: const PdfPreviewScreen(planId: samplePlanId)),
    );
    await settleInk(tester);

    await _tapShare(tester, shared);

    expect(find.textContaining('تعذّرت مشاركة الملف'), findsOneWidget);
    expect(find.textContaining('الخادم'), findsNothing);
  });

  testWidgets('a long plan builds only the pages on screen, each decoded '
      'at the size it is shown', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(
        home: const PdfPreviewScreen(planId: samplePlanId),
        overrides: [
          pdfRasterizerProvider.overrideWithValue(const _ManyPages(40)),
        ],
      ),
    );
    await settleInk(tester);

    final images = tester.widgetList<Image>(find.byType(Image)).toList();
    expect(images, isNotEmpty);
    expect(images.length, lessThan(10));
    for (final image in images) {
      expect(image.image, isA<ResizeImage>());
      final width = (image.image as ResizeImage).width!;
      // Phone width at the test's pixel ratio, not the 144-dpi raster.
      expect(width, lessThanOrEqualTo(phone.width * 3));
    }

    await tester.scrollUntilVisible(
      find.bySemanticsLabel('الصفحة 40 من 40'),
      600,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.bySemanticsLabel('الصفحة 40 من 40'), findsOneWidget);
  });
}
