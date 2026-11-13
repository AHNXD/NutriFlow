import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/ui_v2/screens/library/library_screen.dart';
import 'package:nutri_flow/ui_v2/screens/patients/patient_profile_screen.dart';
import 'package:nutri_flow/ui_v2/screens/pdf/pdf_preview_screen.dart';
import 'package:nutri_flow/ui_v2/screens/onboarding/onboarding_screen.dart';
import 'package:nutri_flow/ui_v2/screens/onboarding/setup_screen.dart';
import 'package:nutri_flow/ui_v2/screens/settings/settings_screen.dart';
import '../support/screenshot.dart' show decodeImages;
import 'package:nutri_flow/ui_v2/shell/ink_shell.dart';
import 'package:nutri_flow/ui_v2/util/format.dart';

import 'support/ink_harness.dart';

/// The remaining screens across the review matrix (all right to left).
void main() {
  setUpAll(loadInkFonts);

  final looks = <(String, Size, Brightness, double)>[
    ('phone-light', phone, Brightness.light, 1),
    ('phone-dark', phone, Brightness.dark, 1),
    ('small-light', smallPhone, Brightness.light, 1),
    ('phone-large-text', phone, Brightness.light, 2),
    ('tablet-light', tablet, Brightness.light, 1),
  ];

  Future<void> shoot(
    WidgetTester tester,
    String name,
    Widget home, {
    FakeBehaviour fakes = const FakeBehaviour(),
  }) async {
    await tester.pumpWidget(inkApp(home: home, fakes: fakes));
    await settleInk(tester);
    expect(tester.takeException(), isNull);
    await capture(tester, name);
  }

  for (final (look, size, b, scale) in looks) {
    testWidgets('patients $look', (tester) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await shoot(tester, 'patients-$look', const InkShell(initial: InkTab.patients));
      expect(find.text('سارة أحمد'), findsOneWidget);
    });

    testWidgets('plans $look', (tester) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await shoot(tester, 'plans-$look', const InkShell(initial: InkTab.plans));
      expect(find.text('جارية الآن'), findsOneWidget);
    });

    testWidgets('food bank $look', (tester) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await shoot(tester, 'food-$look', const InkShell(initial: InkTab.food));
    });

    testWidgets('recipes library $look', (tester) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await shoot(tester, 'library-recipes-$look', const LibraryScreen(kind: LibraryKind.recipes));
    });

    testWidgets('settings $look', (tester) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await shoot(tester, 'settings-$look', const SettingsScreen());
      expect(find.text('لا تغييرات'), findsOneWidget);
    });

    testWidgets('onboarding $look', (tester) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await shoot(
        tester,
        'onboarding-$look',
        OnboardingScreen(onDone: () {}),
        fakes: const FakeBehaviour(noProfile: true),
      );
    });

    testWidgets('setup $look', (tester) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await shoot(tester, 'setup-$look', const SetupScreen());
    });

    testWidgets('patient profile $look', (tester) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await shoot(
        tester,
        'profile-$look',
        PatientProfileScreen(patientKey: Fold.of('سارة أحمد')),
      );
    });
  }

  testWidgets('patients: search folds spelling, empty and error', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(inkApp(home: const InkShell(initial: InkTab.patients)));
    await settleInk(tester);
    await tester.enterText(find.byType(TextField).first, 'ساره');
    await settleInk(tester);
    expect(find.text('سارة أحمد'), findsOneWidget);
    expect(find.text('محمد خالد'), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'زينب');
    await settleInk(tester);
    expect(find.text('لا نتائج لـ «زينب».'), findsOneWidget);
    await capture(tester, 'patients-no-results');
  });

  testWidgets('plans empty', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await shoot(
      tester,
      'plans-empty',
      const InkShell(initial: InkTab.plans),
      fakes: const FakeBehaviour(fail: true),
    );
    expect(find.text('تعذّر تحميل الخطط'), findsOneWidget);
  });

  testWidgets('food sheet portion slider and food form', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(inkApp(home: const InkShell(initial: InkTab.food)));
    await settleInk(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('^خبز عربي')));
    await settleInk(tester);
    expect(find.text('عدد الحصص'), findsOneWidget);
    // Two portions: every figure doubles.
    await tester.drag(find.byType(Slider), const Offset(-60, 0));
    await settleInk(tester);
    await capture(tester, 'food-sheet');
    expect(tester.takeException(), isNull);
  });

  for (final kind in LibraryKind.values) {
    testWidgets('library ${kind.name}', (tester) async {
      setWindow(tester, phone);
      setLook(tester);
      await shoot(tester, 'library-${kind.name}', LibraryScreen(kind: kind));
      await tester.tap(find.text(kind == LibraryKind.foodLists ? 'إضافة إلى مسموح' : 'إضافة ${kind.noun}'));
      await settleInk(tester);
      expect(tester.takeException(), isNull);
      await capture(tester, 'library-${kind.name}-form');
    });
  }

  testWidgets('pdf preview: pages, then the design sheet', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(inkApp(home: const PdfPreviewScreen(planId: samplePlanId)));
    await settleInk(tester);
    await decodeImages(tester);
    expect(find.text('مشاركة الملف'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await capture(tester, 'pdf-phone-light');
    await tester.tap(find.text('التصميم'));
    await settleInk(tester);
    expect(find.text('حبر طازج'), findsWidgets);
    await capture(tester, 'pdf-design-sheet');
  });

  for (final (name, fakes, text) in [
    ('unavailable', const FakeBehaviour(pdfUnavailable: true), 'إنشاء الملفات غير متاح'),
    ('error', const FakeBehaviour(pdfFails: true), 'تعذّر تجهيز الملف'),
  ]) {
    testWidgets('pdf preview $name', (tester) async {
      setWindow(tester, phone);
      setLook(tester);
      await shoot(tester, 'pdf-$name', const PdfPreviewScreen(planId: samplePlanId), fakes: fakes);
      expect(find.textContaining(text), findsOneWidget);
    });
  }

  testWidgets('settings: editing the name enables save', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(inkApp(home: const SettingsScreen()));
    await settleInk(tester);
    await tester.enterText(find.byType(TextField).first, 'عيادة النخيل');
    await settleInk(tester);
    expect(find.text('حفظ التغييرات'), findsOneWidget);
    await tester.tap(find.text('حفظ التغييرات'));
    await settleInk(tester);
    expect(find.text('لا تغييرات'), findsOneWidget);
  });

  testWidgets('patients error', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await shoot(
      tester,
      'patients-error',
      const InkShell(initial: InkTab.patients),
      fakes: const FakeBehaviour(fail: true),
    );
    expect(find.text('تعذّر تحميل المرضى'), findsOneWidget);
  });

  test('needs are read back from calculator notes', () {
    final n = Needs.fromNotes(
      'السعرات المستهدفة: 1850 سعرة يوميًا\nبروتين 120 غ · كارب 190 غ · دهون 60 غ',
    );
    expect(n?.kcal, 1850);
    expect(n?.protein, 120);
    expect(n?.carb, 190);
    expect(n?.fat, 60);
    expect(Needs.fromNotes('ملاحظة يدوية'), isNull);
  });
}
