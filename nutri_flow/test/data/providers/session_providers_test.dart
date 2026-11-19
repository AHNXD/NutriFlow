import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/data/providers/session_providers.dart';
import 'package:nutri_flow/services/auth_service.dart';

import '../../support/fake_auth.dart';

/// Points path_provider's temporary folder at a fresh folder for one test.
Directory _fakeTemporaryFolder() {
  final tmp = Directory.systemTemp.createTempSync('nutriflow-session');
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        ..setMockMethodCallHandler(channel, (_) async => tmp.path);
  addTearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });
  return tmp;
}

/// The clean-up runs alongside the session (sign-out does not wait for
/// it): polls until it is done. The cap is generous because the full suite
/// runs many test files at once and file I/O can lag; a passing run stops
/// polling as soon as the files are gone.
Future<List<String>> _sharedPdfsLeftIn(Directory dir) async {
  for (var i = 0; i < 500 && _sharedPdfsIn(dir).isNotEmpty; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  return _sharedPdfsIn(dir);
}

List<String> _sharedPdfsIn(Directory dir) => [
  for (final e in dir.listSync(recursive: true))
    if (e is File && e.uri.pathSegments.last.startsWith('nutriflow-')) e.path,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('signing out leaves no shared plan PDF on the device', () async {
    final tmp = _fakeTemporaryFolder();
    File('${tmp.path}/nutriflow-plan-1.pdf').writeAsStringSync('%PDF-1');
    Directory('${tmp.path}/nutriflow-share').createSync();
    File(
      '${tmp.path}/nutriflow-share/nutriflow-plan-2.pdf',
    ).writeAsStringSync('%PDF-1');
    final auth = FakeAuthService();
    final container = ProviderContainer(
      overrides: [authServiceProvider.overrideWithValue(auth)],
    );
    addTearDown(container.dispose);
    await container.read(sessionProvider.future);
    // The session start may have cleared them already; put them back.
    File('${tmp.path}/nutriflow-plan-1.pdf').writeAsStringSync('%PDF-1');

    await container.read(sessionProvider.notifier).signOut();

    expect(auth.signOuts, 1);
    expect(await _sharedPdfsLeftIn(tmp), isEmpty);
  });

  test('a session that starts signed out removes copies a killed app '
      'left behind', () async {
    final tmp = _fakeTemporaryFolder();
    File('${tmp.path}/nutriflow-plan-1.pdf').writeAsStringSync('%PDF-1');
    final container = ProviderContainer(
      overrides: [
        authServiceProvider.overrideWithValue(FakeAuthService(signedIn: false)),
      ],
    );
    addTearDown(container.dispose);

    expect(await container.read(sessionProvider.future), isA<SignedOut>());

    expect(await _sharedPdfsLeftIn(tmp), isEmpty);
  });

  group('password rules match the backend (Python counts code points)', () {
    test('five emoji (ten UTF-16 units) are too short', () {
      expect(passwordProblem('😀🍎🥕🥑🍋'), PasswordProblem.tooShort);
    });

    test('distinct characters are code points, not UTF-16 halves', () {
      // Python: len 10, set of 3 -> weak. UTF-16 halves made it 4+ distinct.
      expect(
        passwordProblem('😀🍎🥕😀🍎🥕😀🍎🥕😀'),
        PasswordProblem.tooSimple,
      );
    });

    test('Arabic-Indic digits only are as weak as Latin digits', () {
      expect(passwordProblem('٠١٢٣٤٥٦٧٨٩'), PasswordProblem.tooSimple);
      expect(passwordProblem('۰۱۲۳۴۵۶۷۸۹'), PasswordProblem.tooSimple);
      expect(passwordProblem('0123456789'), PasswordProblem.tooSimple);
    });

    test('a good Arabic password passes', () {
      expect(passwordProblem('كلمة-سر-قوية'), isNull);
    });
  });
}
