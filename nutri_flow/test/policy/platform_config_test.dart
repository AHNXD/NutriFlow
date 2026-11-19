// Release settings outside Dart: the Android build, the manifests and the
// web page. Read as text, so a template regeneration or a hand edit that
// drops one of them fails here instead of in a store review.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

/// The directives of the page's Content-Security-Policy meta tag.
Map<String, List<String>> _csp(String html) {
  final meta = RegExp(
    r'<meta\s+http-equiv="Content-Security-Policy"\s+content="([^"]*)"',
    caseSensitive: false,
  ).firstMatch(html);
  expect(meta, isNotNull, reason: 'web/index.html has no CSP meta tag');
  return {
    for (final d in meta!.group(1)!.split(';'))
      if (d.trim().isNotEmpty)
        d.trim().split(RegExp(r'\s+')).first: d
            .trim()
            .split(RegExp(r'\s+'))
            .skip(1)
            .toList(),
  };
}

void main() {
  group('Android', () {
    final gradle = _read('android/app/build.gradle.kts');

    test('ships under its own application id, not the template one', () {
      expect(gradle, contains('applicationId = "com.techtoc.nutriflow"'));
      expect(gradle, contains('namespace = "com.techtoc.nutriflow"'));
      expect(gradle, isNot(contains('com.example')));
      expect(
        File(
          'android/app/src/main/kotlin/com/techtoc/nutriflow/MainActivity.kt',
        ).readAsStringSync(),
        contains('package com.techtoc.nutriflow'),
      );
    });

    test('a release is never signed with the debug key', () {
      expect(gradle, isNot(contains('signingConfigs.getByName("debug")')));
      expect(gradle, contains('rootProject.file("key.properties")'));
      // Without key.properties a release build stops with a message.
      expect(gradle, contains('throw GradleException('));
      expect(File('android/key.properties.example').existsSync(), isTrue);
      expect(_read('android/.gitignore'), contains('key.properties'));
    });

    test('asks only for the network: every other permission is unused', () {
      // image_picker uses the system photo picker (no storage permission);
      // the camera is never opened. A plugin that adds one shows up in the
      // merged manifest (build/app/intermediates/merged_manifests).
      final manifest = _read('android/app/src/main/AndroidManifest.xml');
      final permissions = RegExp(
        r'<uses-permission\s+android:name="([^"]+)"',
      ).allMatches(manifest).map((m) => m.group(1)).toSet();
      expect(permissions, {'android.permission.INTERNET'});
    });

    test('release builds shrink code and resources (R8)', () {
      expect(gradle, contains('isMinifyEnabled = true'));
      expect(gradle, contains('isShrinkResources = true'));
    });

    test('app data is not backed up or moved to another device', () {
      final manifest = _read('android/app/src/main/AndroidManifest.xml');
      expect(manifest, contains('android:allowBackup="false"'));
      expect(manifest, contains('android:fullBackupContent="false"'));
      expect(
        manifest,
        contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
      );
      final rules = _read(
        'android/app/src/main/res/xml/data_extraction_rules.xml',
      );
      for (final section in ['cloud-backup', 'device-transfer']) {
        final body = RegExp(
          '<$section>(.*?)</$section>',
          dotAll: true,
        ).firstMatch(rules)?.group(1);
        expect(body, isNotNull, reason: section);
        for (final domain in ['root', 'file', 'database', 'sharedpref']) {
          expect(
            body,
            contains('<exclude domain="$domain" />'),
            reason: '$section $domain',
          );
        }
      }
    });
  });

  group('iOS', () {
    const keys = ['NSPhotoLibraryUsageDescription', 'NSCameraUsageDescription'];

    test('the camera text does not claim a use the app does not make', () {
      // The app picks from the gallery only. image_picker links camera
      // code, so App Store validation needs the key; it says so.
      expect(
        _read('ios/Runner/en.lproj/InfoPlist.strings'),
        contains('does not use the camera'),
      );
    });

    test('says why it asks for photos and the camera, in both languages', () {
      final plist = _read('ios/Runner/Info.plist');
      for (final key in keys) {
        expect(plist, contains('<key>$key</key>'), reason: key);
      }
      expect(plist, contains('<key>CFBundleLocalizations</key>'));
      for (final lang in ['ar', 'en']) {
        final strings = _read('ios/Runner/$lang.lproj/InfoPlist.strings');
        for (final key in keys) {
          expect(strings, contains('"$key" = "'), reason: '$lang $key');
        }
      }
      expect(
        _read('ios/Runner/ar.lproj/InfoPlist.strings'),
        matches(RegExp('[؀-ۿ]')),
      );
      // Registered in the Xcode project, or the files are not bundled.
      final project = _read('ios/Runner.xcodeproj/project.pbxproj');
      expect(project, contains('path = ar.lproj/InfoPlist.strings;'));
      expect(project, contains('path = en.lproj/InfoPlist.strings;'));
      expect(project, contains('InfoPlist.strings in Resources */,'));
    });
  });

  group('macOS', () {
    test('ships under its own bundle id', () {
      expect(
        _read('macos/Runner/Configs/AppInfo.xcconfig'),
        contains('PRODUCT_BUNDLE_IDENTIFIER = com.TechToc.nutriFlow\n'),
      );
    });

    test('the release sandbox allows only what the app uses', () {
      // Network: Supabase and the PDF service. Read-only, user-selected
      // files: the image picker's open panel. Nothing else.
      final keys = RegExp('<key>([^<]+)</key>')
          .allMatches(_read('macos/Runner/Release.entitlements'))
          .map((m) => m.group(1))
          .toSet();
      expect(keys, {
        'com.apple.security.app-sandbox',
        'com.apple.security.network.client',
        'com.apple.security.files.user-selected.read-only',
      });
    });
  });

  test('no platform still carries a template id', () {
    for (final path in [
      'android/app/build.gradle.kts',
      'ios/Runner.xcodeproj/project.pbxproj',
      'macos/Runner.xcodeproj/project.pbxproj',
      'macos/Runner/Configs/AppInfo.xcconfig',
      'linux/CMakeLists.txt',
    ]) {
      expect(_read(path), isNot(contains('com.example')), reason: path);
    }
  });

  group('web', () {
    Map<String, List<String>> page() => _csp(_read('web/index.html'));

    test('the page has a strict Content-Security-Policy', () {
      final csp = page();
      expect(csp['default-src'], ["'self'"]);
      expect(csp['object-src'], ["'none'"]);
      expect(csp['base-uri'], ["'self'"]);
      expect(csp['form-action'], ["'none'"]);
    });

    test('scripts: own files and WebAssembly only, never eval', () {
      final script = page()['script-src']!;
      expect(script, contains("'self'"));
      // CanvasKit compiles WebAssembly; this allows that and nothing else.
      expect(script, contains("'wasm-unsafe-eval'"));
      expect(script, isNot(contains("'unsafe-eval'")));
      expect(script, isNot(contains("'unsafe-inline'")));
      expect(script, isNot(contains('https:')));
      expect(script, isNot(contains('*')));
    });

    test('nothing is fetched or sent over plain http', () {
      for (final MapEntry(:key, :value) in page().entries) {
        expect(
          value.where((s) => s.startsWith('http:') || s == '*'),
          isEmpty,
          reason: key,
        );
      }
    });
  });
}
