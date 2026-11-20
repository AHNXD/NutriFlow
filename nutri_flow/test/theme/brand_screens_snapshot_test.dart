// Review screenshots of the logo in the app's headers: every screen that
// shows it, in light and dark, Arabic and English, on a normal phone and
// on the smallest phone with doubled text (the admin's wide layout on a
// tablet). Skipped unless NF_SNAPSHOTS=1; then the PNGs are written to
// NF_SNAPSHOT_DIR. A normal `flutter test` run skips every case.
//
//   NF_SNAPSHOTS=1 NF_SNAPSHOT_DIR=/abs/dir \
//     flutter test test/theme/brand_screens_snapshot_test.dart

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/app.dart';
import 'package:nutri_flow/features/admin/admin_shell.dart';
import 'package:nutri_flow/features/calculator/calculator_screen.dart';
import 'package:nutri_flow/features/patients/patient_profile_screen.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_preview_screen.dart';
import 'package:nutri_flow/features/plan_builder/plan_builder_screen.dart';
import 'package:nutri_flow/features/settings/settings_screen.dart';
import 'package:nutri_flow/routing/app_shell.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/theme/appearance.dart';

import '../support/app_harness.dart';

final bool _on = Platform.environment['NF_SNAPSHOTS'] == '1';
final String _dir = Platform.environment['NF_SNAPSHOT_DIR'] ?? '';

const _small = Size(320, 568);

class _Screen {
  const _Screen(this.name, this.home, {this.admin = false, this.auth});

  final String name;
  final Widget Function() home;
  final bool admin;
  final AuthService Function()? auth;
}

final _screens = <_Screen>[
  _Screen('home', () => const AppShell()),
  _Screen('patients', () => const AppShell(initial: AppTab.patients)),
  _Screen('plans', () => const AppShell(initial: AppTab.plans)),
  _Screen('settings', () => const SettingsScreen()),
  _Screen('calculator', () => const CalculatorScreen()),
  _Screen('plan-builder', () => const PlanBuilderScreen(planId: samplePlanId)),
  _Screen('pdf-preview', () => const PdfPreviewScreen(planId: samplePlanId)),
  _Screen(
    'patient-profile',
    () => const PatientProfileScreen(patientId: 'pt-sara'),
  ),
  _Screen('admin-overview', () => const AdminShell(), admin: true),
  _Screen(
    'sign-in',
    () => const AppEntrance(),
    auth: () => FakeAuthService(signedIn: false),
  ),
];

const _boundary = Key('snapshot');

void main() {
  setUpAll(loadInkFonts);

  final looks = [
    for (final language in AppLanguage.values)
      for (final brightness in Brightness.values)
        for (final (size, scale) in [(phone, 1.0), (_small, 2.0)])
          (language, brightness, size, scale),
  ];

  for (final s in _screens) {
    for (final (language, brightness, size, scale) in looks) {
      final name =
          '${s.name}-${language.code}-${brightness.name}-'
          '${size == _small ? 'small-x2' : 'phone'}';
      testWidgets(name, skip: !_on, (tester) async {
        await _shoot(tester, s, language, brightness, size, scale, name);
      });
    }
  }
  // The wide admin layout: the rail shows the lockup, the page does not.
  for (final language in AppLanguage.values) {
    for (final brightness in Brightness.values) {
      final name = 'admin-overview-wide-${language.code}-${brightness.name}';
      testWidgets(name, skip: !_on, (tester) async {
        await _shoot(
          tester,
          _screens.firstWhere((s) => s.name == 'admin-overview'),
          language,
          brightness,
          tablet,
          1,
          name,
        );
      });
    }
  }
}

Future<void> _shoot(
  WidgetTester tester,
  _Screen s,
  AppLanguage language,
  Brightness brightness,
  Size size,
  double scale,
  String name,
) async {
  setWindow(tester, size);
  setLook(tester, brightness: brightness, textScale: scale);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _boundary,
      child: inkApp(
        home: s.home(),
        auth:
            s.auth?.call() ??
            (s.admin ? FakeAuthService(account: sampleAdmin) : null),
        admin: s.admin ? FakeAdminService() : null,
        overrides: [
          initialAppearanceProvider.overrideWithValue(
            Appearance(language: language),
          ),
        ],
      ),
    ),
  );
  await settleInk(tester);
  expect(tester.takeException(), isNull);
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(
      pixelRatio: tester.view.devicePixelRatio,
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (_dir.isEmpty) return;
    File('$_dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}
