import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../services/pdf_export_service.dart';
import '../services/supabase_client_provider.dart';

/// The call that builds a plan's PDF on the server. A provider so the
/// preview can be shown in tests without a network.
final pdfExportServiceProvider = Provider<PdfExportService>(
  (ref) => PdfExportService(),
);

/// The colour identity the PDF should use. Null keeps the service default;
/// the v2 app overrides it with its current palette.
final pdfPaletteProvider = Provider<String?>((ref) => null);

/// The signed-in user's access token, if any (none while the app has no
/// sign-in). Read defensively: tests and unconfigured builds have no client.
final pdfAccessTokenProvider = Provider<String?>((ref) {
  try {
    return ref.watch(supabaseClientProvider).auth.currentSession?.accessToken;
  } catch (_) {
    return null;
  }
});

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
final pdfPreviewProvider = AsyncNotifierProvider.autoDispose
    .family<PdfPreviewNotifier, PdfPreviewData, String>(PdfPreviewNotifier.new);

class PdfPreviewNotifier
    extends AutoDisposeFamilyAsyncNotifier<PdfPreviewData, String> {
  @override
  Future<PdfPreviewData> build(String planId) async {
    final bytes = await ref
        .read(pdfExportServiceProvider)
        .generatePlanPdf(
          planId,
          palette: ref.read(pdfPaletteProvider),
          accessToken: ref.read(pdfAccessTokenProvider),
        );
    final pages = await ref.read(pdfRasterizerProvider).pages(bytes);
    return PdfPreviewData(bytes: bytes, pages: pages);
  }

  /// Builds the PDF again, keeping the current pages visible meanwhile.
  Future<void> regenerate() async {
    state = const AsyncLoading<PdfPreviewData>().copyWithPrevious(state);
    state = await AsyncValue.guard(() => build(arg));
  }
}
