import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:nutri_flow/data/repositories/admin_profile_repository.dart';
import 'package:nutri_flow/data/repositories/image_upload.dart';
import 'package:nutri_flow/features/admin/admin_shell.dart';
import 'package:nutri_flow/features/admin/dietitians_screen.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/admin_service.dart';
import 'package:nutri_flow/services/gallery_picker.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/sheets.dart';

import '../../data/repositories/image_bytes.dart';
import '../../support/app_harness.dart';

final AppLocalizations _l10n = lookupAppLocalizations(const Locale('ar'));

/// The fake admin, with a profile save that can be held open.
class _HeldAdmin extends FakeAdminService {
  Completer<void>? hold;

  @override
  Future<DietitianProfile> saveProfile(DietitianProfile profile) async {
    await hold?.future;
    return await super.saveProfile(profile);
  }
}

/// What the photo library hands back next: bytes, or a refusal.
class _Gallery {
  Uint8List? next;
  bool refuse = false;

  Future<Uint8List?> pick() async {
    if (refuse) throw Exception('photo_access_denied');
    return next;
  }
}

Future<({_HeldAdmin admin, _Gallery gallery})> _openSheet(
  WidgetTester tester, {
  String dietitian = 'د. لينا مراد',
}) async {
  setWindow(tester, const Size(1280, 860));
  final admin = _HeldAdmin();
  final gallery = _Gallery();
  await tester.pumpWidget(
    inkApp(
      home: const AdminShell(initial: AdminTab.dietitians),
      auth: FakeAuthService(account: sampleAdmin),
      admin: admin,
      overrides: [galleryPickerProvider.overrideWithValue(gallery.pick)],
    ),
  );
  await settleInk(tester);
  await tester.tap(find.text(dietitian));
  await settleInk(tester);
  final edit = find.text(_l10n.adminProfileEdit);
  await tester.ensureVisible(edit);
  await settleInk(tester);
  await tester.tap(edit);
  await settleInk(tester);
  expect(find.byType(InkSheetScaffold), findsOneWidget);
  return (admin: admin, gallery: gallery);
}

/// The sheet's [i]th field: name, clinic name, phone, email, address.
Future<void> _type(WidgetTester tester, int i, String text) async {
  final field = find
      .descendant(
        of: find.byType(InkSheetScaffold),
        matching: find.byType(TextFormField),
      )
      .at(i);
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  await tester.pump();
}

Future<void> _tapInSheet(WidgetTester tester, String label) async {
  final f = find.descendant(
    of: find.byType(InkSheetScaffold),
    matching: find.text(label),
  );
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await settleInk(tester);
}

final Finder _save = find.byWidgetPredicate(
  (w) => w is InkButton && w.label == _l10n.actionSave,
);

Future<void> _tapSave(WidgetTester tester, {bool settle = true}) async {
  await tester.ensureVisible(_save);
  await tester.tap(_save);
  if (settle) {
    await settleInk(tester);
  } else {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

void main() {
  setUpAll(loadInkFonts);

  testWidgets('the detail shows the clinic profile read only, with Edit', (
    tester,
  ) async {
    setWindow(tester, const Size(1280, 860));
    await tester.pumpWidget(
      inkApp(
        home: const AdminShell(initial: AdminTab.dietitians),
        auth: FakeAuthService(account: sampleAdmin),
        admin: FakeAdminService(),
      ),
    );
    await settleInk(tester);
    await tester.tap(find.text('د. لينا مراد'));
    await settleInk(tester);
    expect(find.text(_l10n.adminProfileSection), findsOneWidget);
    expect(find.text('عيادة النخيل للتغذية'), findsOneWidget);
    expect(find.text(_l10n.adminProfileEdit), findsOneWidget);
  });

  testWidgets('the admin edits every field, the logo and the photo', (
    tester,
  ) async {
    final s = await _openSheet(tester);
    // The saved values are in the fields.
    expect(find.text('عيادة النخيل للتغذية'), findsWidgets);

    await _type(tester, 0, 'د. لينا مراد الحاج');
    await _type(tester, 1, 'مركز النخيل');
    await _type(tester, 2, '+961 3 000 111');
    await _type(tester, 3, 'hello@nakheel.clinic');
    await _type(tester, 4, 'صيدا، الشارع العام');

    s.gallery.next = png();
    await _tapInSheet(tester, _l10n.widgetsProfileAddLogo);
    expect(find.text(_l10n.widgetsProfileChangeLogo), findsOneWidget);
    s.gallery.next = jpeg();
    await _tapInSheet(tester, _l10n.profileAddPhoto);
    expect(find.text(_l10n.profileChangePhoto), findsOneWidget);

    await _tapSave(tester);

    expect(
      [for (final u in s.admin.profileUploads) (u.dietitianId, u.kind)],
      [('d1', ProfileImageKind.logo), ('d1', ProfileImageKind.photo)],
    );
    final saved = s.admin.savedProfiles.single;
    expect(saved.ownerId, 'd1');
    expect(saved.name, 'د. لينا مراد الحاج');
    expect(saved.clinicName, 'مركز النخيل');
    expect(saved.phone, '+961 3 000 111');
    expect(saved.email, 'hello@nakheel.clinic');
    expect(saved.address, 'صيدا، الشارع العام');
    expect(saved.logoUrl, contains('/dietitian-logo/d1/logo-'));
    expect(saved.photoUrl, contains('/dietitian-logo/d1/photo-'));

    // Closed, said, and the detail shows what was saved.
    expect(find.byType(InkSheetScaffold), findsNothing);
    expect(find.text(_l10n.widgetsProfileSaved), findsOneWidget);
    expect(find.text('مركز النخيل'), findsOneWidget);
  });

  testWidgets('a removed image and emptied fields are saved as cleared', (
    tester,
  ) async {
    final s = await _openSheet(tester);
    s.gallery.next = png();
    await _tapInSheet(tester, _l10n.widgetsProfileAddLogo);
    await _tapInSheet(tester, _l10n.adminProfileRemoveLogo);
    expect(find.text(_l10n.widgetsProfileAddLogo), findsOneWidget);
    await _type(tester, 4, '');

    await _tapSave(tester);

    expect(s.admin.profileUploads, isEmpty);
    expect(s.admin.savedProfiles.single.logoUrl, isNull);
    expect(s.admin.savedProfiles.single.address, isNull);
    expect(s.admin.savedProfiles.single.clinicName, 'عيادة النخيل للتغذية');
  });

  testWidgets('a pick that is not an image is refused in words, and kept '
      'nowhere', (tester) async {
    final s = await _openSheet(tester);
    s.gallery.next = html();
    await _tapInSheet(tester, _l10n.widgetsProfileAddLogo);

    expect(find.text(_l10n.widgetsErrorNotAnImage), findsOneWidget);
    // No preview: the button still offers to add one.
    expect(find.text(_l10n.widgetsProfileAddLogo), findsOneWidget);
    await _tapSave(tester);
    expect(s.admin.profileUploads, isEmpty);
    expect(s.admin.savedProfiles, hasLength(1));
    expect(s.admin.savedProfiles.single.logoUrl, isNull);
  });

  testWidgets('an image over 2 MB is refused in words; nothing is uploaded '
      'or saved', (tester) async {
    final s = await _openSheet(tester);
    s.gallery.next = png(size: maxImageUploadBytes + 1);
    await _tapInSheet(tester, _l10n.profileAddPhoto);

    await _tapSave(tester);

    expect(find.text(_l10n.widgetsErrorImageTooLarge), findsOneWidget);
    expect(s.admin.profileUploads, isEmpty);
    expect(s.admin.savedProfiles, isEmpty);
    // Still open, to pick another.
    expect(find.byType(InkSheetScaffold), findsOneWidget);
  });

  testWidgets('a refused photo library is said, not dropped', (tester) async {
    final s = await _openSheet(tester);
    s.gallery.refuse = true;
    await _tapInSheet(tester, _l10n.profileAddPhoto);
    expect(tester.takeException(), isNull);
    expect(find.text(_l10n.widgetsProfilePhotosFailed), findsOneWidget);
  });

  testWidgets('a save the server forbids is said in the sheet', (tester) async {
    final s = await _openSheet(tester);
    s.admin.failProfileSave = AdminFailureCode.forbidden;
    await _type(tester, 1, 'مركز النخيل');

    await _tapSave(tester);

    expect(find.text(_l10n.adminErrorForbidden), findsOneWidget);
    expect(s.admin.savedProfiles, isEmpty);
    expect(find.byType(InkSheetScaffold), findsOneWidget);
  });

  testWidgets('a field the database would refuse is said on the field', (
    tester,
  ) async {
    final s = await _openSheet(tester);
    await _type(tester, 3, 'not-an-email');
    await _tapSave(tester);
    expect(find.text(_l10n.widgetsProfileEmailInvalid), findsOneWidget);
    expect(s.admin.savedProfiles, isEmpty);
  });

  testWidgets('a sheet swiped away mid-save leaves the detail open and says '
      'the save', (tester) async {
    final s = await _openSheet(tester);
    s.admin.hold = Completer<void>();
    await _type(tester, 1, 'مركز النخيل');
    await _tapSave(tester, settle: false);
    await tester.fling(
      find.descendant(
        of: find.byType(InkSheetScaffold),
        matching: find.text(_l10n.adminProfileEditTitle),
      ),
      const Offset(0, 600),
      3000,
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(InkSheetScaffold), findsNothing);

    s.admin.hold!.complete();
    await settleInk(tester);
    expect(tester.takeException(), isNull);
    expect(s.admin.savedProfiles.single.clinicName, 'مركز النخيل');
    expect(find.byType(DietitianDetail), findsOneWidget);
    expect(find.text(_l10n.widgetsProfileSaved), findsOneWidget);
  });

  testWidgets('a save that fails after the sheet was swiped away is still '
      'said', (tester) async {
    final s = await _openSheet(tester);
    s.admin
      ..hold = Completer<void>()
      ..failProfileSave = AdminFailureCode.forbidden;
    await _type(tester, 1, 'مركز النخيل');
    await _tapSave(tester, settle: false);
    await tester.fling(
      find.descendant(
        of: find.byType(InkSheetScaffold),
        matching: find.text(_l10n.adminProfileEditTitle),
      ),
      const Offset(0, 600),
      3000,
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(InkSheetScaffold), findsNothing);

    s.admin.hold!.complete();
    await settleInk(tester);
    expect(tester.takeException(), isNull);
    expect(s.admin.savedProfiles, isEmpty);
    expect(find.text(_l10n.adminErrorForbidden), findsOneWidget);
    expect(find.text(_l10n.widgetsProfileSaved), findsNothing);
  });

  testWidgets("the logo's initial follows the clinic name as it is typed", (
    tester,
  ) async {
    await _openSheet(tester);
    await _type(tester, 1, 'Zeta Clinic');
    expect(
      find.descendant(
        of: find.byType(InkSheetScaffold),
        matching: find.text('Z'),
      ),
      findsOneWidget,
    );
  });
}
