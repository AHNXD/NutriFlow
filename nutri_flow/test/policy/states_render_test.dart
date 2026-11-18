import 'package:flutter/widgets.dart' show Locale;
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/features/library/library_screen.dart';
import 'package:nutri_flow/features/onboarding/onboarding_screen.dart';
import 'package:nutri_flow/features/onboarding/setup_screen.dart';
import 'package:nutri_flow/features/patients/patient_profile_screen.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_preview_screen.dart';
import 'package:nutri_flow/features/settings/settings_screen.dart';
import 'package:nutri_flow/routing/app_shell.dart';
import 'package:nutri_flow/routing/library_kind.dart';

import '../support/app_harness.dart';
import '../support/screenshot.dart' show decodeImages;

/// The remaining screens across the review matrix (all right to left).
/// Expected dates follow the fixtures, which follow today.
final _ar = lookupAppLocalizations(const Locale('ar'));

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
      await shoot(
        tester,
        'patients-$look',
        const AppShell(initial: AppTab.patients),
      );
      expect(find.text('سارة أحمد'), findsOneWidget);
    });

    testWidgets('plans $look', (tester) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await shoot(tester, 'plans-$look', const AppShell(initial: AppTab.plans));
      expect(find.text('جارية الآن'), findsOneWidget);
    });

    testWidgets('food bank $look', (tester) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await shoot(tester, 'food-$look', const AppShell(initial: AppTab.food));
    });

    testWidgets('recipes library $look', (tester) async {
      setWindow(tester, size);
      setLook(tester, brightness: b, textScale: scale);
      await shoot(
        tester,
        'library-recipes-$look',
        const LibraryScreen(kind: LibraryKind.recipes),
      );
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
        const PatientProfileScreen(patientId: 'pt-sara'),
      );
    });
  }

  testWidgets('patients: search folds spelling, empty and error', (
    tester,
  ) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(home: const AppShell(initial: AppTab.patients)),
    );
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
      const AppShell(initial: AppTab.plans),
      fakes: const FakeBehaviour(fail: true),
    );
    expect(find.text('تعذّر تحميل الخطط'), findsOneWidget);
  });

  testWidgets('food sheet portion slider and food form', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(inkApp(home: const AppShell(initial: AppTab.food)));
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
      await tester.tap(
        find.text(
          kind == LibraryKind.foodLists
              ? 'إضافة إلى مسموح'
              : 'إضافة ${kind.noun}',
        ),
      );
      await settleInk(tester);
      expect(tester.takeException(), isNull);
      await capture(tester, 'library-${kind.name}-form');
    });
  }

  testWidgets('pdf preview: pages, then the design sheet', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(home: const PdfPreviewScreen(planId: samplePlanId)),
    );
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
    (
      'unavailable',
      const FakeBehaviour(pdfUnavailable: true),
      'إنشاء الملفات غير متاح',
    ),
    ('error', const FakeBehaviour(pdfFails: true), 'تعذّر تجهيز الملف'),
  ]) {
    testWidgets('pdf preview $name', (tester) async {
      setWindow(tester, phone);
      setLook(tester);
      await shoot(
        tester,
        'pdf-$name',
        const PdfPreviewScreen(planId: samplePlanId),
        fakes: fakes,
      );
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
      const AppShell(initial: AppTab.patients),
      fakes: const FakeBehaviour(fail: true),
    );
    expect(find.text('تعذّر تحميل المرضى'), findsOneWidget);
  });

  testWidgets(
    'profile: needs from plan targets, measurements trend, add a measurement',
    (tester) async {
      setWindow(tester, phone);
      setLook(tester);
      await tester.pumpWidget(
        inkApp(home: const PatientProfileScreen(patientId: 'pt-sara')),
      );
      await settleInk(tester);
      // Targets come from the plan's columns (1850), not from note text.
      expect(
        find.text('من خطة ${_ar.dayMonth(fixtureDay(11, 9))}'),
        findsOneWidget,
      );
      expect(find.textContaining('1.5'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('إضافة قياس'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await settleInk(tester);
      expect(find.text('81'), findsOneWidget); // latest weight
      await capture(tester, 'profile-measurements');
      await tester.tap(find.text('إضافة قياس'));
      await settleInk(tester);
      await tester.tap(find.text('حفظ القياس'));
      await settleInk(tester);
      expect(find.text('سجّل الوزن أو الخصر أو نسبة الدهون.'), findsOneWidget);
    },
  );
}
