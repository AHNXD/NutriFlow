import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/features/admin/admin_shell.dart';
import 'package:nutri_flow/features/admin/app_settings_screen.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/admin_service.dart';
import 'package:nutri_flow/theme/appearance.dart';
import 'package:nutri_flow/widgets/auth_notice.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/preference_controls.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

import '../../support/app_harness.dart';

final AppLocalizations _ar = lookupAppLocalizations(const Locale('ar'));
final AppLocalizations _en = lookupAppLocalizations(const Locale('en'));

Future<FakeAdminService> _pump(
  WidgetTester tester, {
  FakeAdminService? admin,
  Size size = phone,
}) async {
  setWindow(tester, size);
  final fake = admin ?? FakeAdminService();
  await tester.pumpWidget(
    inkApp(
      home: const AdminShell(initial: AdminTab.settings),
      auth: FakeAuthService(account: sampleAdmin),
      admin: fake,
    ),
  );
  await settleInk(tester);
  return fake;
}

/// The text field under [label].
Finder _field(String label) => find.descendant(
  of: find.ancestor(
    of: find.text(label, findRichText: true),
    matching: find.byType(InkField),
  ),
  matching: find.byType(TextFormField),
);

String _textOf(WidgetTester tester, String label) =>
    tester.widget<TextFormField>(_field(label)).controller!.text;

Future<void> _type(WidgetTester tester, String label, String text) async {
  await tester.ensureVisible(_field(label));
  await tester.enterText(_field(label), text);
  await tester.pump();
}

/// Scrolls the settings page until [f] is built (the list below the
/// fold is built lazily).
Future<void> _scrollTo(WidgetTester tester, Finder f) =>
    tester.scrollUntilVisible(
      f,
      200,
      scrollable: find
          .descendant(
            of: find.byType(AppSettingsScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );

Future<void> _save(WidgetTester tester) async {
  final save = find.text(_ar.actionSave);
  await tester.ensureVisible(save);
  await tester.pump();
  await tester.tap(save);
  await settleInk(tester);
}

void main() {
  setUpAll(loadInkFonts);

  testWidgets('loads what the server has, with the footer help line', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byType(AppSettingsScreen), findsOneWidget);
    expect(find.text(_ar.adminSettingsSupportLead), findsOneWidget);
    expect(_textOf(tester, _ar.adminSettingsPhoneLabel), '+961 1 234 567');
    expect(
      _textOf(tester, _ar.adminSettingsEmailLabel),
      'support@nutriflow.app',
    );
    expect(
      _textOf(tester, _ar.adminSettingsWebsiteLabel),
      'https://nutriflow.app',
    );
    // The device preferences the admin had nowhere else to change.
    await _scrollTo(tester, find.byType(AppearanceControl));
    expect(find.byType(AppearanceControl), findsOneWidget);
    await _scrollTo(tester, find.byType(LanguageControl));
    expect(find.byType(LanguageControl), findsOneWidget);
  });

  testWidgets('saves: Arabic digits as Latin, then says it', (tester) async {
    final admin = await _pump(tester);
    await _type(tester, _ar.adminSettingsPhoneLabel, ' +٩٦٦ ٥٥ ١٢٣ ٤٥٦٧ ');
    await _save(tester);
    expect(admin.calls.where((c) => c.startsWith('save')), ['save-settings']);
    final saved = admin.savedSettings.single;
    expect(saved.supportPhone, '+966 55 123 4567');
    expect(saved.supportEmail, 'support@nutriflow.app');
    expect(saved.supportWebsite, 'https://nutriflow.app');
    expect(find.text(_ar.adminSettingsSaved), findsOneWidget);
    // The field shows what was stored.
    expect(_textOf(tester, _ar.adminSettingsPhoneLabel), '+966 55 123 4567');
  });

  testWidgets('a bad phone number is said and nothing is saved', (
    tester,
  ) async {
    final admin = await _pump(tester);
    await _type(tester, _ar.adminSettingsPhoneLabel, 'call us');
    await _save(tester);
    expect(find.text(_ar.adminSettingsPhoneInvalid), findsOneWidget);
    expect(admin.savedSettings, isEmpty);
  });

  testWidgets('an empty number (and email) saves as null', (tester) async {
    final admin = await _pump(tester);
    await _type(tester, _ar.adminSettingsPhoneLabel, '   ');
    await _type(tester, _ar.adminSettingsEmailLabel, '');
    await _save(tester);
    final saved = admin.savedSettings.single;
    expect(saved.supportPhone, isNull);
    expect(saved.supportEmail, isNull);
    expect(saved.supportWebsite, 'https://nutriflow.app');
    expect(find.text(_ar.adminSettingsSaved), findsOneWidget);
  });

  testWidgets('a website without http:// or https:// is refused', (
    tester,
  ) async {
    final admin = await _pump(tester);
    await _type(tester, _ar.adminSettingsWebsiteLabel, 'nutriflow.app');
    await _save(tester);
    expect(find.text(_ar.adminSettingsWebsiteInvalid), findsOneWidget);
    expect(admin.savedSettings, isEmpty);

    await _type(tester, _ar.adminSettingsWebsiteLabel, 'https://nutriflow.app');
    await _type(tester, _ar.adminSettingsEmailLabel, 'not-an-email');
    await _save(tester);
    expect(find.text(_ar.adminSettingsWebsiteInvalid), findsNothing);
    expect(find.text(_ar.adminSettingsEmailInvalid), findsOneWidget);
    expect(admin.savedSettings, isEmpty);
  });

  testWidgets('a save the server refuses is said above the button; the '
      'typed values stay', (tester) async {
    final admin = FakeAdminService()
      ..failSettingsSave = AdminFailureCode.invalidRequest;
    await _pump(tester, admin: admin);
    await _type(tester, _ar.adminSettingsPhoneLabel, '+961 70 000 000');
    await _save(tester);
    expect(
      find.descendant(
        of: find.byType(AuthNotice),
        matching: find.text(_ar.adminErrorInvalidRequest),
      ),
      findsOneWidget,
    );
    expect(find.text(_ar.adminSettingsSaved), findsNothing);
    expect(_textOf(tester, _ar.adminSettingsPhoneLabel), '+961 70 000 000');

    // Fixed on the server's side: the next save goes through and the
    // notice goes away.
    admin.failSettingsSave = null;
    await _save(tester);
    expect(find.byType(AuthNotice), findsNothing);
    expect(admin.savedSettings.single.supportPhone, '+961 70 000 000');
  });

  testWidgets('nothing set yet: empty fields, and the first save', (
    tester,
  ) async {
    final admin = await _pump(tester, admin: FakeAdminService(empty: true));
    expect(_textOf(tester, _ar.adminSettingsPhoneLabel), isEmpty);
    await _type(tester, _ar.adminSettingsPhoneLabel, '+961 1 234 567');
    await _save(tester);
    expect(admin.savedSettings.single.supportPhone, '+961 1 234 567');
    expect(admin.savedSettings.single.supportEmail, isNull);
  });

  testWidgets('a failed load says so, with a retry, and no form', (
    tester,
  ) async {
    await _pump(
      tester,
      admin: FakeAdminService(behaviour: const FakeBehaviour(fail: true)),
    );
    expect(find.text(_ar.adminSettingsLoadFailed), findsOneWidget);
    expect(find.text(_ar.actionRetry), findsOneWidget);
    expect(_field(_ar.adminSettingsPhoneLabel), findsNothing);
    // The device preferences still work without the server.
    await _scrollTo(tester, find.byType(LanguageControl));
    expect(find.byType(LanguageControl), findsOneWidget);
  });

  testWidgets('the admin can switch the app to English here', (tester) async {
    await _pump(tester);
    final english = find.text(_ar.languageEnglish);
    await _scrollTo(tester, english);
    // Clear of the bottom bar.
    await tester.ensureVisible(english);
    await tester.pump();
    await tester.tap(english);
    await settleInk(tester);
    expect(find.text(_en.adminTabSettings), findsWidgets);
    expect(find.text(_en.languageTitle), findsOneWidget);
  });

  testWidgets('five tabs fit the bottom bar at 320 pt with 2x text', (
    tester,
  ) async {
    setLook(tester, textScale: 2);
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    try {
      setWindow(tester, const Size(320, 568));
      await tester.pumpWidget(
        inkApp(
          home: const AdminShell(),
          auth: FakeAuthService(account: sampleAdmin),
          admin: FakeAdminService(),
        ),
      );
      await settleInk(tester);
      for (final tab in AdminTab.values) {
        expect(find.bySemanticsLabel(tab.barLabel(_ar)), findsWidgets);
      }
      await tester.tap(find.bySemanticsLabel(_ar.adminTabSettings).last);
      await settleInk(tester);
      expect(find.byType(AppSettingsScreen), findsOneWidget);
    } finally {
      FlutterError.onError = previous;
    }
    expect(errors, isEmpty, reason: errors.map((e) => '$e').join('\n'));
  });

  // Five tabs share a phone's width: at the default text size no label is
  // cut short with an ellipsis, in either language, down to 320 pt.
  for (final language in AppLanguage.values) {
    for (final width in [320.0, 360.0, 390.0]) {
      testWidgets('every bar label is whole: ${language.name} at $width pt', (
        tester,
      ) async {
        setWindow(tester, Size(width, 700));
        await tester.pumpWidget(
          inkApp(
            home: const AdminShell(),
            auth: FakeAuthService(account: sampleAdmin),
            admin: FakeAdminService(),
            overrides: [
              initialAppearanceProvider.overrideWithValue(
                Appearance(language: language),
              ),
            ],
          ),
        );
        await settleInk(tester);
        final l10n = language == AppLanguage.english ? _en : _ar;
        for (final tab in AdminTab.values) {
          final label = tester.renderObject<RenderParagraph>(
            find
                .descendant(
                  of: find.byType(FrostedBar),
                  matching: find.text(tab.barLabel(l10n)),
                )
                .last,
          );
          expect(label.didExceedMaxLines, isFalse, reason: tab.name);
        }
      });
    }
  }
}
