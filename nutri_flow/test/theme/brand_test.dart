// The logo and the app share one set of colours, and the brand files, the
// app's copy of the art and the platform launch assets stay in step.
// brand/ lives at the repository root, next to nutri_flow/.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/brand.dart';
import 'package:nutri_flow/theme/brand_art.dart';
import 'package:nutri_flow/theme/ink_palettes.dart';
import 'package:nutri_flow/theme/ink_theme.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/brand.dart';

String _read(String path) => File(path).readAsStringSync();

/// Every colour an SVG paints with, upper-cased.
Set<String> _fills(String svg) => RegExp(
  '(?:fill|stroke)="(#[0-9A-Fa-f]{6})"',
).allMatches(svg).map((m) => m.group(1)!.toUpperCase()).toSet();

/// The drawing alone: no title, label or size attributes.
String _geometry(String svg) => svg
    .replaceAll(RegExp('<title>.*?</title>'), '')
    .replaceAll(RegExp(' role="img" aria-label="[^"]*"'), '')
    .trim();

final InkColors _light = inkColorsFor(Brightness.light);
final InkColors _dark = inkColorsFor(Brightness.dark);

void main() {
  group('brand files use the palette colours', () {
    test('mark on light: brand blue only', () {
      expect(_fills(_read('../brand/logo/mark-light.svg')), {
        brandHex(_light.brand),
      });
    });

    test('mark on dark: near-white ink and the mint accent', () {
      expect(_fills(_read('../brand/logo/mark-dark.svg')), {
        brandHex(_dark.ink),
        brandHex(_dark.accent),
      });
    });

    test('one-colour marks', () {
      expect(_fills(_read('../brand/logo/mark-mono.svg')), {
        brandHex(_light.ink),
      });
      expect(_fills(_read('../brand/logo/mark-mono-reverse.svg')), {
        brandHex(_light.onBrand),
      });
    });

    test('lockups: the mark colours and the ink of each mode', () {
      for (final f in ['horizontal', 'horizontal-rtl', 'stacked']) {
        expect(_fills(_read('../brand/logo/lockup-$f-light.svg')), {
          brandHex(_light.brand),
          brandHex(_light.ink),
        }, reason: f);
        expect(_fills(_read('../brand/logo/lockup-$f-dark.svg')), {
          brandHex(_dark.ink),
          brandHex(_dark.accent),
        }, reason: f);
      }
    });

    test('app icon: the brand tile, white mark, mint dot', () {
      expect(_fills(_read('../brand/icon/app-icon.svg')), {
        brandHex(_light.brand),
        brandHex(_light.onBrand),
        brandHex(_light.accent),
      });
      // The adaptive icon's background colour is the same brand blue.
      expect(
        _read('android/app/src/main/res/values/colors.xml'),
        contains(
          '<color name="ic_launcher_background">'
          '${brandHex(_light.brand)}</color>',
        ),
      );
    });
  });

  group("the app's copy of the art matches brand/", () {
    test('mark and lockups, filled with the palette, equal the files', () {
      final light = BrandColours.logo(_light, Brightness.light);
      final dark = BrandColours.logo(_dark, Brightness.dark);
      for (final (art, file, colours) in [
        (BrandArt.mark, 'mark-light', light),
        (BrandArt.mark, 'mark-dark', dark),
        (BrandArt.lockup, 'lockup-horizontal-light', light),
        (BrandArt.lockup, 'lockup-horizontal-dark', dark),
        (BrandArt.lockupRtl, 'lockup-horizontal-rtl-light', light),
        (BrandArt.lockupRtl, 'lockup-horizontal-rtl-dark', dark),
      ]) {
        expect(
          fillBrandArt(art, colours),
          _geometry(_read('../brand/logo/$file.svg')),
          reason: file,
        );
      }
    });

    test('the lockup aspect ratio is the file viewBox', () {
      final m = RegExp(
        'viewBox="0 0 ([0-9.]+) ([0-9.]+)"',
      ).firstMatch(_read('../brand/logo/lockup-horizontal-light.svg'))!;
      expect(
        BrandArt.lockupAspect,
        closeTo(double.parse(m.group(1)!) / double.parse(m.group(2)!), 1e-9),
      );
    });
  });

  group('launch screens', () {
    test('Android: page colour per mode, brand tile, Android 12 splash', () {
      const res = 'android/app/src/main/res';
      expect(
        _read('$res/values/splash_colors.xml'),
        contains(brandHex(_light.canvas)),
      );
      expect(
        _read('$res/values-night/splash_colors.xml'),
        contains(brandHex(_dark.canvas)),
      );
      for (final dir in ['drawable', 'drawable-v21']) {
        final bg = _read('$res/$dir/launch_background.xml');
        expect(bg, contains('@color/splash_background'), reason: dir);
        expect(bg, contains('@drawable/splash_logo'), reason: dir);
      }
      for (final dir in ['values-v31', 'values-night-v31']) {
        final styles = _read('$res/$dir/styles.xml');
        expect(styles, contains('windowSplashScreenAnimatedIcon'));
        expect(styles, contains('@color/splash_background'));
      }
      for (final d in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi']) {
        expect(File('$res/drawable-$d/splash_logo.png').existsSync(), isTrue);
      }
    });

    test('iOS: page colour per appearance, launch image', () {
      final colour = _read(
        'ios/Runner/Assets.xcassets/LaunchBackground.colorset/Contents.json',
      );
      String comps(Color c) {
        String h(double v) =>
            '0x${(v * 255).round().toRadixString(16).padLeft(2, '0')}'
                .toUpperCase()
                .replaceFirst('0X', '0x');
        return '"blue" : "${h(c.b)}", "green" : "${h(c.g)}", '
            '"red" : "${h(c.r)}"';
      }

      expect(colour, contains(comps(_light.canvas)));
      expect(colour, contains(comps(_dark.canvas)));
      final board = _read('ios/Runner/Base.lproj/LaunchScreen.storyboard');
      expect(board, contains('name="LaunchBackground"'));
      expect(board, contains('image="LaunchImage"'));
    });
  });

  group('display name is NutriFlow everywhere', () {
    test('Android, iOS, macOS, web', () {
      expect(
        _read('android/app/src/main/AndroidManifest.xml'),
        contains('android:label="NutriFlow"'),
      );
      final plist = _read('ios/Runner/Info.plist');
      for (final key in ['CFBundleDisplayName', 'CFBundleName']) {
        expect(
          RegExp(
            '<key>$key</key>\\s*<string>NutriFlow</string>',
          ).hasMatch(plist),
          isTrue,
          reason: key,
        );
      }
      expect(
        _read('macos/Runner/Configs/AppInfo.xcconfig'),
        contains('PRODUCT_NAME = NutriFlow'),
      );
      expect(_read('web/manifest.json'), contains('"name": "NutriFlow"'));
    });
  });

  group('widgets', () {
    Future<void> pump(
      WidgetTester tester,
      Widget child, {
      required Brightness brightness,
      required Locale locale,
    }) => tester.pumpWidget(
      MaterialApp(
        theme: buildInkTheme(brightness),
        locale: locale,
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(body: Center(child: child)),
        ),
      ),
    );

    for (final brightness in Brightness.values) {
      for (final (locale, name) in [
        (const Locale('ar'), 'نيوتري فلو'),
        (const Locale('en'), 'NutriFlow'),
      ]) {
        testWidgets(
          'lockup and tile: ${brightness.name} ${locale.languageCode}',
          (tester) async {
            await pump(
              tester,
              const Column(
                mainAxisSize: MainAxisSize.min,
                children: [BrandLockup(), BrandTile()],
              ),
              brightness: brightness,
              locale: locale,
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            // A picture: its size does not follow the text scale.
            expect(
              tester.getSize(find.byType(BrandLockup)),
              const Size(
                BrandSize.lockupHeight * BrandArt.lockupAspect,
                BrandSize.lockupHeight,
              ),
            );
            expect(find.bySemanticsLabel(name), findsNWidgets(2));
          },
        );
      }
    }
  });
}
