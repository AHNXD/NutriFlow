import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Why a plan's PDF could not be handed to the share sheet.
enum PdfShareFailureCode {
  /// This platform cannot share files (Linux desktop).
  unsupported,

  /// The copy to share could not be written on this device.
  storage,

  /// The share sheet did not open.
  unavailable,
}

/// A failed share. Local to the device: nothing here is the server's.
class PdfShareFailure implements Exception {
  const PdfShareFailure(this.code);

  final PdfShareFailureCode code;

  /// What happened, in the user's words.
  String get message => switch (code) {
    PdfShareFailureCode.unsupported =>
      'مشاركة الملفات غير متاحة على هذا الجهاز.',
    PdfShareFailureCode.storage =>
      'تعذّر تجهيز نسخة من الملف على هذا الجهاز. '
          'تحقق من المساحة المتاحة ثم أعد المحاولة.',
    PdfShareFailureCode.unavailable =>
      'تعذّر فتح نافذة المشاركة على هذا الجهاز. أعد المحاولة.',
  };

  @override
  String toString() => 'PdfShareFailure(${code.name})';
}

/// Hands one file to the platform's share sheet.
typedef ShareCall = Future<ShareResult> Function(ShareParams params);

/// Shares a plan's PDF. The copy a native share sheet needs is written to
/// one folder of the app's own and never outlives its owner: it is removed
/// when the sheet is dismissed, before the next share, at sign-out and
/// when a session starts. A shared copy is not removed as soon as the sheet
/// closes, because the receiving app (Android) may read it after that.
///
/// The web build shares the bytes from memory: nothing is written.
class PdfShareService {
  /// [temporaryDirectory], [share] and [isWeb] are for tests.
  PdfShareService({
    Future<Directory> Function()? temporaryDirectory,
    ShareCall? share,
    bool isWeb = kIsWeb,
  }) : _temporaryDirectory = temporaryDirectory ?? getTemporaryDirectory,
       _share = share ?? SharePlus.instance.share,
       _isWeb = isWeb;

  /// The app's own folder inside the system temporary folder.
  static const folderName = 'nutriflow-share';

  final Future<Directory> Function() _temporaryDirectory;
  final ShareCall _share;
  final bool _isWeb;

  /// Throws [PdfShareFailure].
  Future<void> share({
    required Uint8List bytes,
    required String fileName,
    required String text,
    Rect? origin,
  }) async {
    if (_isWeb) {
      await _open(
        ShareParams(
          files: [
            XFile.fromData(bytes, mimeType: 'application/pdf', name: fileName),
          ],
          fileNameOverrides: [fileName],
          text: text,
        ),
      );
      return;
    }
    // share_plus has no file sharing on Linux; it would throw an Error.
    if (defaultTargetPlatform == TargetPlatform.linux) {
      throw const PdfShareFailure(PdfShareFailureCode.unsupported);
    }
    // The copies of earlier shares go first.
    await clear();
    final file = await _write(bytes, fileName);
    final ShareResult result;
    try {
      result = await _open(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/pdf')],
          text: text,
          sharePositionOrigin: origin,
        ),
      );
    } on PdfShareFailure {
      await _delete(file);
      rethrow;
    }
    // Nothing received it: the copy has no reader left.
    if (result.status == ShareResultStatus.dismissed) await _delete(file);
  }

  /// Removes every copy this app wrote for sharing, the loose
  /// `nutriflow-*.pdf` files earlier versions left in the temporary folder
  /// included. Never throws: a copy that cannot be removed is logged.
  Future<void> clear() async {
    if (_isWeb) return;
    final Directory root;
    try {
      root = await _temporaryDirectory();
    } on MissingPluginException {
      // No file plugin on this platform: nothing was ever written.
      return;
    } on PlatformException catch (e) {
      debugLog('pdf share: temporary folder unavailable: ${e.code}');
      return;
    }
    try {
      final folder = Directory('${root.path}/$folderName');
      if (folder.existsSync()) await folder.delete(recursive: true);
    } on FileSystemException catch (e) {
      debugLog('pdf share: copies not removed: ${e.osError?.errorCode}');
    }
    try {
      if (!root.existsSync()) return;
      await for (final entry in root.list()) {
        final name = entry.uri.pathSegments.last;
        if (entry is File &&
            name.startsWith('nutriflow-') &&
            name.endsWith('.pdf')) {
          await _delete(entry);
        }
      }
    } on FileSystemException catch (e) {
      debugLog('pdf share: old copies not listed: ${e.osError?.errorCode}');
    }
  }

  /// Writes the copy to share into the app's own folder.
  Future<File> _write(Uint8List bytes, String fileName) async {
    try {
      final root = await _temporaryDirectory();
      final folder = Directory('${root.path}/$folderName');
      await folder.create(recursive: true);
      final file = File('${folder.path}/$fileName');
      await file.writeAsBytes(bytes, flush: true);
      return file;
    } on MissingPluginException {
      throw const PdfShareFailure(PdfShareFailureCode.unsupported);
    } on PlatformException catch (e) {
      debugLog('pdf share: temporary folder unavailable: ${e.code}');
      throw const PdfShareFailure(PdfShareFailureCode.storage);
    } on FileSystemException catch (e) {
      debugLog('pdf share: copy not written: ${e.osError?.errorCode}');
      throw const PdfShareFailure(PdfShareFailureCode.storage);
    }
  }

  Future<ShareResult> _open(ShareParams params) async {
    try {
      return await _share(params);
    } on MissingPluginException {
      throw const PdfShareFailure(PdfShareFailureCode.unsupported);
    } on PlatformException catch (e) {
      debugLog('pdf share: share sheet failed: ${e.code}');
      throw const PdfShareFailure(PdfShareFailureCode.unavailable);
    }
  }

  static Future<void> _delete(File file) async {
    try {
      if (file.existsSync()) await file.delete();
    } on FileSystemException catch (e) {
      debugLog('pdf share: copy not removed: ${e.osError?.errorCode}');
    }
  }
}

/// The share step of the PDF preview, and the clean-up the session runs.
final pdfShareServiceProvider = Provider<PdfShareService>(
  (ref) => PdfShareService(),
);
