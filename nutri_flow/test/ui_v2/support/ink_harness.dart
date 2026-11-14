import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/providers/pdf_preview_providers.dart';
import 'package:nutri_flow/services/admin_service.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/ui_v2/appearance.dart';
import 'package:nutri_flow/ui_v2/ink_app.dart';
import 'package:nutri_flow/ui_v2/shell/ink_shell.dart';

import '../../support/fake_data.dart';

export '../../support/fake_data.dart'
    show
        FakeBehaviour,
        samplePlanId,
        FakeAuthService,
        FakeAdminService,
        sampleAdmin,
        sampleDietitian;
export '../../support/screenshot.dart' show capture, setWindow;

const phone = Size(390, 844);
const smallPhone = Size(360, 640);
const tablet = Size(1112, 834);

/// Loads the bundled Fresh Ink faces so captures show real Arabic.
Future<void> loadInkFonts() async {
  Future<ByteData> bytes(String f) async =>
      File('assets/fonts/$f').readAsBytesSync().buffer.asByteData();
  final alexandria = FontLoader('Alexandria')
    ..addFont(bytes('Alexandria-Variable.ttf'));
  final plex = FontLoader('IBMPlexSansArabic')
    ..addFont(bytes('IBMPlexSansArabic-Regular.ttf'))
    ..addFont(bytes('IBMPlexSansArabic-Medium.ttf'))
    ..addFont(bytes('IBMPlexSansArabic-SemiBold.ttf'));
  await Future.wait([alexandria.load(), plex.load()]);
}

/// The v2 app on fake services, at [home] (the shell by default).
Widget inkApp({
  Widget home = const InkShell(),
  FakeBehaviour fakes = const FakeBehaviour(),
  List<Override> overrides = const [],
  AuthService? auth,
  AdminService? admin,
  List<ProviderObserver>? observers,
}) => ProviderScope(
  observers: observers,
  overrides: [
    ...fakeOverrides(fakes, auth, admin),
    pdfPaletteProvider.overrideWith(
      (ref) => ref.watch(appearanceProvider).palette.name,
    ),
    ...overrides,
  ],
  child: NutriFlowInkApp(home: home),
);

/// Sets brightness and text scale for one test, restored afterwards.
void setLook(
  WidgetTester tester, {
  Brightness brightness = Brightness.light,
  double textScale = 1,
  bool reduceMotion = false,
}) {
  final d = tester.platformDispatcher;
  d.platformBrightnessTestValue = brightness;
  d.textScaleFactorTestValue = textScale;
  if (reduceMotion) {
    d.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
  }
  addTearDown(() {
    d.clearPlatformBrightnessTestValue();
    d.clearTextScaleFactorTestValue();
    d.clearAccessibilityFeaturesTestValue();
  });
}

/// Pumps until animations finish and SVG icons have decoded (they load
/// off the fake clock).
Future<void> settleInk(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}
