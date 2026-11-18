import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/l10n/app_failures.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/pdf_share_service.dart';
import 'package:share_plus/share_plus.dart';

final _pdf = Uint8List.fromList('%PDF-1.7'.codeUnits);

Directory _tmp() {
  final dir = Directory.systemTemp.createTempSync('nutriflow-share-svc');
  addTearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  return dir;
}

List<String> _pdfsUnder(Directory dir) => [
  for (final e in dir.listSync(recursive: true))
    if (e is File && e.path.endsWith('.pdf')) e.path,
];

final AppLocalizations _ar = lookupAppLocalizations(const Locale('ar'));

void main() {
  test('the web build shares the bytes from memory, writes nothing', () async {
    var folderAsked = false;
    final sent = <ShareParams>[];
    final service = PdfShareService(
      isWeb: true,
      temporaryDirectory: () async {
        folderAsked = true;
        throw MissingPluginException();
      },
      share: (params) async {
        sent.add(params);
        return const ShareResult('', ShareResultStatus.success);
      },
    );

    await service.share(
      bytes: _pdf,
      fileName: 'nutriflow-plan-1.pdf',
      text: 'الخطة الغذائية',
    );

    expect(folderAsked, isFalse);
    final file = sent.single.files!.single;
    expect(await file.readAsBytes(), _pdf);
    expect(file.mimeType, 'application/pdf');
    expect(sent.single.fileNameOverrides, ['nutriflow-plan-1.pdf']);
  });

  test('Linux, which cannot share files, says so before writing', () async {
    final tmp = _tmp();
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final service = PdfShareService(
      temporaryDirectory: () async => tmp,
      share: (_) async => ShareResult.unavailable,
    );

    await expectLater(
      service.share(bytes: _pdf, fileName: 'nutriflow-p.pdf', text: 't'),
      throwsA(
        isA<PdfShareFailure>().having(
          (f) => f.code,
          'code',
          PdfShareFailureCode.unsupported,
        ),
      ),
    );
    debugDefaultTargetPlatformOverride = null;
    expect(_pdfsUnder(tmp), isEmpty);
  });

  test('a share sheet that fails to open leaves no copy behind', () async {
    final tmp = _tmp();
    final service = PdfShareService(
      temporaryDirectory: () async => tmp,
      share: (_) async => throw PlatformException(code: 'busy'),
    );

    await expectLater(
      service.share(bytes: _pdf, fileName: 'nutriflow-p.pdf', text: 't'),
      throwsA(
        isA<PdfShareFailure>().having(
          (f) => f.code,
          'code',
          PdfShareFailureCode.unavailable,
        ),
      ),
    );
    expect(_pdfsUnder(tmp), isEmpty);
  });

  test('a shared copy stays for the receiving app until cleared', () async {
    final tmp = _tmp();
    final service = PdfShareService(
      temporaryDirectory: () async => tmp,
      share: (_) async => const ShareResult('mail', ShareResultStatus.success),
    );

    await service.share(bytes: _pdf, fileName: 'nutriflow-p.pdf', text: 't');
    expect(_pdfsUnder(tmp), hasLength(1));

    await service.clear();
    expect(_pdfsUnder(tmp), isEmpty);
  });

  test('a copy that cannot be written is a storage failure', () async {
    final tmp = _tmp();
    final service = PdfShareService(
      // A plain file where the folder should be.
      temporaryDirectory: () async {
        File('${tmp.path}/${PdfShareService.folderName}').writeAsStringSync('');
        return tmp;
      },
      share: (_) async => ShareResult.unavailable,
    );

    await expectLater(
      service.share(bytes: _pdf, fileName: 'nutriflow-p.pdf', text: 't'),
      throwsA(
        isA<PdfShareFailure>().having(
          (f) => f.code,
          'code',
          PdfShareFailureCode.storage,
        ),
      ),
    );
  });

  test('clearing without a file plugin does nothing and does not throw', () {
    final service = PdfShareService(
      temporaryDirectory: () async => throw MissingPluginException(),
    );
    expect(service.clear(), completes);
  });

  test('every failure has its own Arabic sentence', () {
    final messages = {
      for (final code in PdfShareFailureCode.values)
        PdfShareFailure(code).message(_ar),
    };
    expect(messages, hasLength(PdfShareFailureCode.values.length));
    expect(messages.where((m) => m.contains('الخادم')), isEmpty);
  });
}
