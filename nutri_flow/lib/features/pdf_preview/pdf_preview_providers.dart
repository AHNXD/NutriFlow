import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/services/pdf_export_service.dart';
import 'package:printing/printing.dart';

/// The call that builds a plan's PDF on the server. A provider so the
/// preview can be shown in tests without a network.
final pdfExportServiceProvider = Provider<PdfExportService>(
  (ref) => PdfExportService(),
);

/// Reads the signed-in user's access token at the moment of the call
/// (refreshed first if about to expire), never a cached one. A failure to
/// read it fails the preview (shown with a retry) rather than sending the
/// request without a token.
final pdfAccessTokenProvider = Provider<Future<String?> Function()>(
  (ref) =>
      () => ref.read(authServiceProvider).freshAccessToken(),
);

/// Turns PDF bytes into one PNG per page for display.
abstract interface class PdfPageRasterizer {
  Future<List<Uint8List>> pages(Uint8List pdf);
}

class PrintingRasterizer implements PdfPageRasterizer {
  const PrintingRasterizer();

  /// Rendered at twice screen density, so text stays sharp on a tablet.
  static const _dpi = 144.0;

  @override
  Future<List<Uint8List>> pages(Uint8List pdf) async => [
    await for (final page in Printing.raster(pdf, dpi: _dpi))
      await page.toPng(),
  ];
}

final pdfRasterizerProvider = Provider<PdfPageRasterizer>(
  (ref) => const PrintingRasterizer(),
);

/// One generated PDF: the file to share and its pages to show.
class PdfPreviewData {
  const PdfPreviewData({required this.bytes, required this.pages});

  final Uint8List bytes;
  final List<Uint8List> pages;
}

/// The plan's PDF as it would be sent. Rebuilding it (after a style change)
/// keeps the previous pages on screen until the new ones are ready.
final AutoDisposeAsyncNotifierProviderFamily<
  PdfPreviewNotifier,
  PdfPreviewData,
  String
>
pdfPreviewProvider = AsyncNotifierProvider.autoDispose
    .family<PdfPreviewNotifier, PdfPreviewData, String>(PdfPreviewNotifier.new);

class PdfPreviewNotifier
    extends AutoDisposeFamilyAsyncNotifier<PdfPreviewData, String> {
  /// Bumped by every build, regeneration and disposal: a result is shown
  /// only if nothing newer started while it was being made.
  int _generation = 0;

  @override
  Future<PdfPreviewData> build(String planId) {
    _generation++;
    ref.onDispose(() => _generation++);
    return _generate(planId);
  }

  Future<PdfPreviewData> _generate(String planId) async {
    final bytes = await ref
        .read(pdfExportServiceProvider)
        .generatePlanPdf(
          planId,
          accessToken: await ref.read(pdfAccessTokenProvider)(),
        );
    final pages = await ref.read(pdfRasterizerProvider).pages(bytes);
    return PdfPreviewData(bytes: bytes, pages: pages);
  }

  /// Builds the PDF again, keeping the current pages visible meanwhile.
  /// When style changes come quickly, the last one wins even if an earlier
  /// render finishes after it.
  Future<void> regenerate() async {
    final generation = ++_generation;
    state = const AsyncLoading<PdfPreviewData>().copyWithPrevious(state);
    final next = await AsyncValue.guard(() => _generate(arg));
    if (generation != _generation) return;
    state = next;
  }
}
