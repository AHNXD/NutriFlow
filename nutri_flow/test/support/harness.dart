import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/theme/app_theme.dart';
import 'package:nutri_flow/widgets/app_shell.dart';

import 'fake_data.dart';

const phone = Size(390, 844);
const smallPhone = Size(360, 640);
const tablet = Size(1112, 834);

/// The app in Arabic, on the fake services, showing [home] (the real shell
/// by default).
Widget testApp(
  Brightness b, {
  Widget home = const AppShell(),
  FakeBehaviour fakes = const FakeBehaviour(),
  AuthService? auth,
}) => ProviderScope(
  overrides: fakeOverrides(fakes, auth),
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(b),
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: home,
  ),
);

/// Pumps until animations finish, then lets short timers (delayed
/// skeletons) run.
Future<void> settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

/// Opens one of the shell's four destinations by its label.
Future<void> goTo(WidgetTester tester, String destination) async {
  await tester.tap(find.text(destination).last);
  await settle(tester);
}
