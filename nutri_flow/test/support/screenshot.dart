// Renders a widget at a given window size and writes it to a PNG — used to
// review screens without a device or a database. Writing happens only when
// `--dart-define=SHOT_DIR=/abs/path` is passed; a normal `flutter test` run
// just lays the screens out and checks they do not throw.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const shotDir = String.fromEnvironment('SHOT_DIR');

/// Sets the test window to [size] at a phone-like pixel ratio.
void setWindow(WidgetTester tester, Size size, {double ratio = 2}) {
  tester.view
    ..physicalSize = size * ratio
    ..devicePixelRatio = ratio;
  addTearDown(tester.view.reset);
}

/// Captures the whole window into `SHOT_DIR/<name>.png`.
Future<void> capture(WidgetTester tester, String name) async {
  if (shotDir.isEmpty) return;
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    // The root layer is already in physical pixels.
    final image = await layer.toImage(
      Offset.zero & (view.size * tester.view.devicePixelRatio),
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$shotDir/$name.png')..createSync(recursive: true);
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

/// Decodes every image on screen in real time (image decoding does not run
/// on the fake test clock), then repaints, so captures show them.
Future<void> decodeImages(WidgetTester tester) async {
  final images = tester.widgetList<Image>(find.byType(Image)).toList();
  final context = tester.element(find.byType(Image).first);
  await tester.runAsync(() async {
    for (final image in images) {
      await precacheImage(image.image, context);
    }
  });
  await tester.pump();
}
