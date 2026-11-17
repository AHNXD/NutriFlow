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
/// keeps the previous pages on screen until the new ones are ready; a
/// failed rebuild still carries them, so the screen reads `hasError` before
/// `valueOrNull`.
final AutoDisposeAsyncNotifierProviderFamily<
  PdfPreviewNotifier,
  PdfPreviewData,
  String
>
pdfPreviewProvider = AsyncNotifierProvider.autoDispose
    .family<PdfPreviewNotifier, PdfPreviewData, String>(PdfPreviewNotifier.new);

class PdfPreviewNotifier
    extends AutoDisposeFamilyAsyncNotifier<PdfPreviewData, String> {
  /// False once this provider is disposed or about to rebuild: a style
  /// saved after the preview closed has nothing to refresh.
  bool _live = false;

  @override
  Future<PdfPreviewData> build(String planId) async {
    _live = true;
    ref.onDispose(() => _live = false);
    final bytes = await ref
        .read(pdfExportServiceProvider)
        .generatePlanPdf(
          planId,
          accessToken: await ref.read(pdfAccessTokenProvider)(),
        );
    final pages = await ref.read(pdfRasterizerProvider).pages(bytes);
    return PdfPreviewData(bytes: bytes, pages: pages);
  }

  /// Builds the PDF again from the saved plan, keeping the current pages
  /// visible meanwhile. A render still running (the first one included) is
  /// dropped, so the last style change wins whatever order the server
  /// answers in.
  void regenerate() {
    if (_live) ref.invalidateSelf();
  }
}
