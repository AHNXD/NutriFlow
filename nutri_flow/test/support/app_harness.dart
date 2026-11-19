import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/app.dart';
import 'package:nutri_flow/routing/app_shell.dart';
import 'package:nutri_flow/services/admin_service.dart';
import 'package:nutri_flow/services/auth_service.dart';

import 'fake_data.dart';

export 'fake_data.dart'
    show
        FakeAdminService,
        FakeAuthService,
        FakeBehaviour,
        fixtureDay,
        fixtureToday,
        sampleAdmin,
        sampleDietitian,
        samplePlanId;
export 'screenshot.dart' show capture, setWindow;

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
  Widget home = const AppShell(),
  FakeBehaviour fakes = const FakeBehaviour(),
  List<Override> overrides = const [],
  AuthService? auth,
  AdminService? admin,
  List<ProviderObserver>? observers,
}) => ProviderScope(
  observers: observers,
  overrides: [...fakeOverrides(fakes, auth, admin), ...overrides],
  child: NutriFlowApp(home: home),
);

/// Sets brightness and text scale for one test, restored afterwards.
void setLook(
  WidgetTester tester, {
  Brightness brightness = Brightness.light,
  double textScale = 1,
  bool reduceMotion = false,
}) {
  final d = tester.platformDispatcher
    ..platformBrightnessTestValue = brightness
    ..textScaleFactorTestValue = textScale;
  if (reduceMotion) {
    d.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
  }
  addTearDown(() {
    d
      ..clearPlatformBrightnessTestValue()
      ..clearTextScaleFactorTestValue()
      ..clearAccessibilityFeaturesTestValue();
  });
}

/// Pumps until animations finish and SVG icons have decoded (they load
/// off the fake clock).
Future<void> settleInk(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}
