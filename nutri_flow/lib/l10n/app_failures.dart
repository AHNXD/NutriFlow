import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/pdf_export_service.dart';
import 'package:nutri_flow/services/pdf_share_service.dart';

/// What a failed PDF export means, in the user's words.
extension PdfExportFailureMessage on PdfExportFailure {
  String message(AppLocalizations l10n) => switch (code) {
    PdfExportFailureCode.network => l10n.corePdfExportNetwork,
    PdfExportFailureCode.timeout => l10n.corePdfExportTimeout,
    PdfExportFailureCode.notFound => l10n.corePdfExportNotFound,
    PdfExportFailureCode.notSignedIn => l10n.corePdfExportNotSignedIn,
    PdfExportFailureCode.forbidden => l10n.corePdfExportForbidden,
    PdfExportFailureCode.tooLarge => l10n.corePdfExportTooLarge,
    PdfExportFailureCode.alreadyExporting => l10n.corePdfExportAlreadyExporting,
    PdfExportFailureCode.serviceUnavailable =>
      l10n.corePdfExportServiceUnavailable,
    PdfExportFailureCode.unknown => l10n.corePdfExportUnknown,
  };
}

/// What a failed PDF share means, in the user's words.
extension PdfShareFailureMessage on PdfShareFailure {
  String message(AppLocalizations l10n) => switch (code) {
    PdfShareFailureCode.unsupported => l10n.corePdfShareUnsupported,
    PdfShareFailureCode.storage => l10n.corePdfShareStorage,
    PdfShareFailureCode.unavailable => l10n.corePdfShareUnavailable,
  };
}
