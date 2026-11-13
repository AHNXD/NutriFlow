import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/ui_v2/screens/patients/patient_profile_screen.dart';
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
