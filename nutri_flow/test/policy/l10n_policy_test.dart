// Every user-facing string goes through AppLocalizations, in both
// languages. These checks make that a build failure, not a review item.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Arabic letters inside a single- or double-quoted Dart string literal.
final _arabicLiteral = RegExp(
  "'[^'\\n]*[\\u0600-\\u06FF][^'\\n]*'|\"[^\"\\n]*[\\u0600-\\u06FF][^\"\\n]*\"",
);

/// Literals that are not user-facing text, with the reason.
const _allowed = {
  // Search folding: the Arabic letters and diacritics it normalises.
  'lib/core/text/fold.dart': 'search normalisation, never displayed',
  // Avatar initial: the '؟' fallback glyph and the definite-article check.
  'lib/core/text/format.dart': 'avatar initial logic',
};

/// The closing line the backend prints by default, previewed verbatim:
/// the PDF is Arabic in every app language.
const _pdfContent = "static const _default = 'كل خطوة تقرّبك من هدفك';";

Map<String, Object?> _arb(String lang) =>
    jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync())
        as Map<String, Object?>;

Set<String> _messages(Map<String, Object?> arb) =>
    arb.keys.where((k) => !k.startsWith('@')).toSet();

/// Top-level placeholder names a message uses.
Set<String> _placeholders(String message) =>
    {for (final m in RegExp(r'\{(\w+)[,}]').allMatches(message)) m.group(1)!}
      ..removeAll(const {'zero', 'one', 'two', 'few', 'many', 'other'});

void main() {
  test('no Arabic text is hard-coded in lib/', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      final path = f.path.replaceAll(Platform.pathSeparator, '/');
      if (f is! File || !path.endsWith('.dart')) continue;
      if (path.startsWith('lib/l10n/gen/') || _allowed.containsKey(path)) {
        continue;
      }
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.startsWith('//') || line == _pdfContent) continue;
        if (_arabicLiteral.hasMatch(line)) {
          offenders.add('$path:${i + 1}: $line');
        }
      }
    }
    expect(offenders, isEmpty, reason: 'move these to lib/l10n/app_*.arb');
  });

  test('English and Arabic have the same keys', () {
    final en = _messages(_arb('en'));
    final ar = _messages(_arb('ar'));
    expect(en.difference(ar), isEmpty, reason: 'missing in Arabic');
    expect(ar.difference(en), isEmpty, reason: 'missing in English');
  });

  test('no message is empty and both languages use the same placeholders', () {
    final en = _arb('en');
    final ar = _arb('ar');
    final problems = <String>[];
    for (final key in _messages(en)) {
      final e = en[key]! as String;
      final a = ar[key]! as String;
      if (e.trim().isEmpty || a.trim().isEmpty) problems.add('$key: empty');
      if (!_placeholders(e).containsAll(_placeholders(a)) ||
          !_placeholders(a).containsAll(_placeholders(e))) {
        problems.add('$key: placeholders differ');
      }
    }
    expect(problems, isEmpty);
  });

  test('the English text is English', () {
    final en = _arb('en');
    final arabicInEnglish = [
      for (final key in _messages(en))
        if (RegExp('[\u0600-\u06FF]').hasMatch(en[key]! as String) &&
            key != 'languageArabic')
          key,
    ];
    expect(arabicInEnglish, isEmpty);
  });
}
