// The logo and the app share one set of colours, and the brand files, the
// app's copy of the art and the platform launch assets stay in step with
// the single colour source, tool/palette_seeds.json.
// brand/ lives at the repository root, next to nutri_flow/.

import 'dart:convert';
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

/// The single colour source.
final Map<String, String> _seeds = {
  for (final e in (jsonDecode(_read('tool/palette_seeds.json')) as Map).entries)
    if (!(e.key as String).startsWith('/'))
      e.key as String: (e.value as String).toUpperCase(),
};

/// True for a colour in the blue range (HSL hue 181–300°) with a visible
/// tint: the old identity's blue and blue-greys.
bool _isBlue(String hex) {
  final c = Color(int.parse('FF${hex.substring(1)}', radix: 16));
  final channels = [c.r, c.g, c.b];
  final spread =
      (channels.reduce((a, b) => a > b ? a : b) -
          channels.reduce((a, b) => a < b ? a : b)) *
      255;
  final hue = HSLColor.fromColor(c).hue;
  return spread >= 1.5 && hue > 180 && hue <= 300;
}

void main() {
  group('the palette follows the single source', () {
    test('the green keeps its value and is the dark primary', () {
      expect(_seeds['green'], '#2FD8A0');
      for (final c in [_light, _dark]) {
        expect(brandHex(c.accent), _seeds['green']);
      }
      expect(_dark.primary, _dark.accent);
    });

    test('the companion: brand tiles, light primary, white on it', () {
      for (final c in [_light, _dark]) {
        expect(brandHex(c.companion), _seeds['companion']);
        expect(c.brand, c.companion);
        expect(brandHex(c.onCompanion), '#FFFFFF');
      }
      expect(_light.primary, _light.companion);
    });

    test('paper and ink seed the light canvas and text', () {
      expect(brandHex(_light.canvas), _seeds['paper']);
      expect(brandHex(_light.ink), _seeds['ink']);
    });

    test('the macro and danger seeds are the fills', () {
      expect(brandHex(_light.protein), _seeds['protein']);
      expect(brandHex(_light.carbs), _seeds['carbs']);
      expect(brandHex(_light.fat), _seeds['fat']);
      expect(brandHex(_light.fiber), _seeds['fiber']);
    });
  });

  group('brand files use the palette colours', () {
    test('mark on light: the companion only, dot included', () {
      expect(_fills(_read('../brand/logo/mark-light.svg')), {
        brandHex(_light.companion),
      });
    });

    test('mark on dark: near-white ink and the green dot', () {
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
          brandHex(_light.companion),
          brandHex(_light.ink),
        }, reason: f);
        expect(_fills(_read('../brand/logo/lockup-$f-dark.svg')), {
          brandHex(_dark.ink),
          brandHex(_dark.accent),
        }, reason: f);
      }
    });

    test('wordmarks: the ink of each mode; one colour for mono', () {
      for (final w in ['wordmark', 'wordmark-en', 'wordmark-ar']) {
        expect(_fills(_read('../brand/logo/$w-light.svg')), {
          brandHex(_light.ink),
        }, reason: w);
        expect(_fills(_read('../brand/logo/$w-dark.svg')), {
          brandHex(_dark.ink),
        }, reason: w);
        expect(_fills(_read('../brand/logo/$w-mono-reverse.svg')), {
          '#FFFFFF',
        }, reason: w);
      }
    });

    test('app icon: the companion tile, white mark, green dot', () {
      final tile = {
        brandHex(_light.companion),
        brandHex(_light.onCompanion),
        brandHex(_light.accent),
      };
      expect(_fills(_read('../brand/icon/app-icon.svg')), tile);
      expect(_fills(_read('../brand/icon/app-icon-rounded.svg')), tile);
      expect(_fills(_read('../brand/icon/adaptive-foreground.svg')), {
        brandHex(_light.onCompanion),
        brandHex(_light.accent),
      });
      // The adaptive icon's background colour is the same companion.
      expect(
        _read('android/app/src/main/res/values/colors.xml'),
        contains(
          '<color name="ic_launcher_background">'
          '${brandHex(_light.companion)}</color>',
        ),
      );
      final pubspec = _read('pubspec.yaml');
      expect(
        pubspec,
        contains('adaptive_icon_background: "${brandHex(_light.companion)}"'),
      );
      expect(pubspec, contains('theme_color: "${brandHex(_light.companion)}"'));
      expect(
        pubspec,
        contains('background_color: "${brandHex(_light.canvas)}"'),
      );
      final manifest = _read('web/manifest.json');
      expect(
        manifest,
        contains('"theme_color": "${brandHex(_light.companion)}"'),
      );
      expect(
        manifest,
        contains('"background_color": "${brandHex(_light.canvas)}"'),
      );
    });

    test('no blue in any logo, icon or concept file', () {
      final files = [
        for (final dir in [
          '../brand/logo',
          '../brand/icon',
          '../brand/concepts',
        ])
          ...Directory(dir)
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.svg')),
      ];
      expect(files, isNotEmpty);
      for (final f in files) {
        for (final colour in _fills(f.readAsStringSync())) {
          expect(_isBlue(colour), isFalse, reason: '${f.path}: $colour');
        }
      }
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
      // Interface Builder's copy of the light colour.
      final m = RegExp(
        r'<namedColor name="LaunchBackground">\s*<color '
        'red="([0-9.]+)" green="([0-9.]+)" blue="([0-9.]+)"',
      ).firstMatch(board)!;
      int byte(int i) => (double.parse(m.group(i)!) * 255).round();
      expect(Color.fromARGB(255, byte(1), byte(2), byte(3)), _light.canvas);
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
