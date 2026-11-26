import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/bootstrap.dart';
import 'package:nutri_flow/core/models/account.dart';
import 'package:nutri_flow/features/auth/account_scope.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/services/pdf_style_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth.dart';

const _aurora = PdfStyleChoice(layoutId: 'aurora', themeId: 'berry');

const _otherDietitian = Account(
  id: 'u-diet-2',
  email: 'sami@clinic.io',
  fullName: 'سامي حداد',
  role: AccountRole.dietitian,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a saved choice is read back for the same user only', () async {
    final store = await PdfStyleStore.open();
    expect(store.read('u-1'), isNull);

    await store.write('u-1', _aurora);

    expect((await PdfStyleStore.open()).read('u-1'), _aurora);
    expect(store.read('u-2'), isNull);
  });

  test('a stored value that cannot be read is no choice', () async {
    SharedPreferences.setMockInitialValues({
      'pdf_style.last.v1.u-1': 'not json',
      'pdf_style.last.v1.u-2': '{"layout": 3}',
      'pdf_style.last.v1.u-3': 42,
      'pdf_style.last.v1.u-4': '{"layout": "", "theme": "berry"}',
    });
    final store = await PdfStyleStore.open();
    for (final user in ['u-1', 'u-2', 'u-3', 'u-4']) {
      expect(store.read(user), isNull, reason: user);
    }
  });

  test('storage that throws on read gives no choice instead of an error', () {
    final store = PdfStyleStore(_BrokenPrefs());
    expect(store.read('u-1'), isNull);
  });

  test('storage that throws on write does not throw', () async {
    final store = PdfStyleStore(_BrokenPrefs());
    await expectLater(store.write('u-1', _aurora), completes);
  });

  group('the last choice', () {
    ProviderContainer container({PdfStyleStore? store, AuthService? auth}) {
      final c = ProviderContainer(
        overrides: [
          pdfStyleStoreProvider.overrideWithValue(store),
          authServiceProvider.overrideWithValue(auth ?? FakeAuthService()),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('starts from what the device saved for the signed-in user', () async {
      final store = await PdfStyleStore.open();
      await store.write(sampleDietitian.id, _aurora);
      await store.write(
        'someone-else',
        const PdfStyleChoice(layoutId: 'noir', themeId: 'amber'),
      );
      expect(container(store: store).read(lastPdfStyleProvider), _aurora);
    });

    test('is remembered for the session and saved for the next one', () async {
      final store = await PdfStyleStore.open();
      final c = container(store: store);
      expect(c.read(lastPdfStyleProvider), isNull);

      c.read(lastPdfStyleProvider.notifier).remember(_aurora);
      expect(c.read(lastPdfStyleProvider), _aurora);
      await Future<void>.delayed(Duration.zero);
      expect((await PdfStyleStore.open()).read(sampleDietitian.id), _aurora);
    });

    test('a failed save keeps the choice for the session, with no unhandled '
        'error', () async {
      final c = container(store: PdfStyleStore(_BrokenPrefs()));
      c.read(lastPdfStyleProvider.notifier).remember(_aurora);
      await Future<void>.delayed(Duration.zero);
      expect(c.read(lastPdfStyleProvider), _aurora);
    });

    test('without a store, lasts the session only', () {
      final c = container();
      c.read(lastPdfStyleProvider.notifier).remember(_aurora);
      expect(c.read(lastPdfStyleProvider), _aurora);
    });

    test('signed out, nothing is read or saved', () async {
      final store = await PdfStyleStore.open();
      await store.write(sampleDietitian.id, _aurora);
      final c = container(store: store, auth: FakeAuthService(signedIn: false));
      expect(c.read(lastPdfStyleProvider), isNull);
    });
  });

  testWidgets('a new user on the device starts without the last user’s '
      'choice, and gets their own back on return', (tester) async {
    final store = (await tester.runAsync(PdfStyleStore.open))!;
    final auth = FakeAuthService();
    late WidgetRef ref;
    await tester.pumpWidget(
      AccountScope(
        auth: auth,
        overrides: [pdfStyleStoreProvider.overrideWithValue(store)],
        child: Consumer(
          builder: (context, r, _) {
            ref = r;
            return Text(
              '${r.watch(lastPdfStyleProvider)}',
              textDirection: TextDirection.ltr,
            );
          },
        ),
      ),
    );
    expect(ref.read(lastPdfStyleProvider), isNull);
    ref.read(lastPdfStyleProvider.notifier).remember(_aurora);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));

    Future<void> switchTo(Account account) async {
      await auth.signOut();
      auth.account = account;
      await auth.signIn(email: account.email, password: auth.password);
      await tester.pumpAndSettle();
    }

    await switchTo(_otherDietitian);
    expect(ref.read(lastPdfStyleProvider), isNull);
    expect(find.text('null'), findsOneWidget);

    await switchTo(sampleDietitian);
    expect(ref.read(lastPdfStyleProvider), _aurora);
  });

  test('a device store that cannot be opened still starts the app', () async {
    final store = await openPdfStyleStore(
      open: () => Future<PdfStyleStore>.error(
        PlatformException(code: 'prefs-unavailable'),
      ),
    );
    expect(store, isNull);
  });
}

/// Storage that throws on every call (a platform channel that is not
/// there, a corrupt preferences file).
class _BrokenPrefs extends Fake implements SharedPreferences {
  @override
  Object? get(String key) => throw PlatformException(code: 'read_failed');

  @override
  Future<bool> setString(String key, String value) async =>
      throw PlatformException(code: 'write_failed');
}
