// The brand fills, `brand`, `brandDeep` and `companion` (Forest), are the
// same value in both modes. They are fills: tiles, the hero gradient,
// logo plates. As an icon or text colour on the canvas or a surface they
// fail in dark mode (Forest is 2.95:1 on the dark surface, under the 3:1
// minimum for a meaningful graphic). A brand-coloured mark on a surface
// reads `primary` instead (Forest in light, the green in dark).
//
// This scans lib/ outside lib/theme/ and fails on any read of those slots
// whose nearest enclosing call is not a fill. A deliberate foreground
// use on a known fill (for example Forest on the mint `onBrandAccent`
// circle, 4.5:1 in both modes) is marked by a `// Fill pair:` comment on
// the line above, naming the pair and its contrast.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Calls whose `color:` paints an area, not a mark.
const _fills = {
  'BoxDecoration',
  'ShapeDecoration',
  'LinearGradient',
  'RadialGradient',
  'ColoredBox',
  'Container',
  'Material',
  'DecoratedBox',
};

final _read = RegExp(
  r'(?<![\w.])(?:c|ink|context\.ink)\.(brand|brandDeep|companion)\b',
);

/// The name of the call whose argument list holds [offset] in [src], or
/// null when there is none.
String? _enclosingCall(String src, int offset) {
  var depth = 0;
  for (var i = offset - 1; i >= 0; i--) {
    final ch = src[i];
    if (ch == ')' || ch == ']' || ch == '}') {
      depth++;
    } else if (ch == '[' || ch == '{') {
      if (depth > 0) depth--;
    } else if (ch == '(') {
      if (depth > 0) {
        depth--;
        continue;
      }
      final name = RegExp(
        r'([A-Za-z_][\w.]*)\s*$',
      ).firstMatch(src.substring(0, i))?.group(1);
      return name?.split('.').last;
    }
  }
  return null;
}

void main() {
  test('brand fills are never an icon or text colour outside lib/theme', () {
    final offenders = <String>[];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => !f.path.split(Platform.pathSeparator).contains('theme'));
    for (final file in files) {
      final lines = file.readAsLinesSync();
      // Comments stripped line by line, so a parenthesis in prose cannot
      // throw the call search off. Line count is kept.
      final code = lines
          .map((l) => l.replaceFirst(RegExp(r'//.*$'), ''))
          .join('\n');
      for (final m in _read.allMatches(code)) {
        final line = '\n'.allMatches(code.substring(0, m.start)).length;
        if (line > 0 && lines[line - 1].contains('// Fill pair:')) continue;
        final call = _enclosingCall(code, m.start);
        if (call != null && _fills.contains(call)) continue;
        offenders.add(
          '${file.path}:${line + 1}: ${m.group(0)} inside ${call ?? '?'}(...)',
        );
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'Forest is a fill: use `primary` for a brand-coloured icon or '
          'text on a surface, or mark a checked pair with `// Fill pair:`.',
    );
  });
}
