import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/theme/app_theme.dart';
import 'package:nutri_flow/widgets/app_shell.dart';

/// The shell at every window size the app supports.
///
/// A RenderFlex overflow or a failed layout surfaces here as an exception.
/// The short laptop heights matter: the extended rail once took the whole
/// window down to a blank screen at 1280 px and wider, which a full-height
/// test never caught.
void main() {
  setUpAll(() async {
    final loader = FontLoader('Cairo')
      ..addFont(
        Future.value(
          File(
            'assets/fonts/Cairo-Variable.ttf',
          ).readAsBytesSync().buffer.asByteData(),
        ),
      );
    await loader.load();
  });

  Widget app(Brightness b) => ProviderScope(
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(b),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const AppShell(),
    ),
  );

  const sizes = <String, Size>{
    'small phone': Size(360, 640),
    'phone': Size(430, 932),
    'tablet portrait': Size(834, 1112),
    'tablet landscape': Size(1112, 834),
    'laptop at the label threshold': Size(1200, 900),
    'short laptop': Size(1280, 600),
    'laptop': Size(1440, 700),
    'wide short': Size(1600, 600),
  };

  for (final MapEntry(key: name, value: size) in sizes.entries) {
    for (final b in Brightness.values) {
      testWidgets('shell lays out on $name (${b.name})', (tester) async {
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(app(b));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);

        if (size.width < 600) {
          expect(find.byType(NavigationBar), findsOneWidget);
          expect(find.byType(NavigationRail), findsNothing);
        } else {
          expect(find.byType(NavigationRail), findsOneWidget);
          expect(find.byType(NavigationBar), findsNothing);
        }
        // Every destination is reachable at every width.
        for (final d in appDestinations) {
          expect(find.text(d.label), findsWidgets);
        }
      });
    }
  }

  testWidgets('switching destinations keeps the bar and lands on the banks', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(430, 932)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(Brightness.light));
    await tester.pump();
    await tester.tap(find.text('البنوك').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('الوصفات'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Keeps the license asset declared: main() reads it at startup.
  test('font licence is bundled', () {
    expect(File('assets/fonts/OFL.txt').existsSync(), isTrue);
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('assets/fonts/OFL.txt'),
    );
  });
}
