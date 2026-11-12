import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/screens/home/setup_required_screen.dart';

import '../support/harness.dart';
import '../support/screenshot.dart';

/// The design-review sweep: every screen on the smallest supported phone,
/// at the largest text scale with bold text, in both themes. Each cell must
/// lay out without overflow and pass Flutter's tap-target, labelled-target
/// and text-contrast guidelines. Shots land in SHOT_DIR as
/// `NN--<screen>--<theme>--rtl.png`.
void main() {
  setUpAll(loadAppFonts);

  final screens = <(String, List<String>)>[
    ('plans', []),
    ('new-plan', ['خطة جديدة']),
    ('plan-days', ['سارة أحمد']),
    ('plan-drinks', ['سارة أحمد', 'tab:المشروبات']),
    ('plan-supplements', ['سارة أحمد', 'tab:المكملات']),
    ('plan-food-lists', ['سارة أحمد', 'tab:الأطعمة']),
    ('plan-closing', ['سارة أحمد', 'tab:الختام']),
    ('pdf-preview', ['سارة أحمد', 'معاينة PDF']),
    ('calculator', ['nav:الآلة الحاسبة']),
    ('banks', ['nav:البنوك']),
    ('recipes', ['nav:البنوك', 'الوصفات']),
    ('recipe-form', ['nav:البنوك', 'الوصفات', 'وصفة جديدة']),
    ('exchange', ['nav:البنوك', 'بنك الحصص']),
    ('exchange-form', ['nav:البنوك', 'بنك الحصص', 'صنف جديد']),
    ('drinks', ['nav:البنوك', 'المشروبات المساعدة']),
    ('drink-form', ['nav:البنوك', 'المشروبات المساعدة', 'مشروب جديد']),
    ('supplements', ['nav:البنوك', 'المكملات الغذائية']),
    ('supplement-sheet', ['nav:البنوك', 'المكملات الغذائية', 'مكمّل جديد']),
    ('food-lists', ['nav:البنوك', 'المسموح والممنوع']),
    ('tips', ['nav:البنوك', 'النصائح']),
    ('tip-sheet', ['nav:البنوك', 'النصائح', 'نصيحة جديدة']),
    ('messages', ['nav:البنوك', 'الرسائل التحفيزية']),
    ('settings', ['nav:الإعدادات']),
    ('setup-required', ['setup']),
  ];

  final report = StringBuffer();
  tearDownAll(() {
    if (shotDir.isEmpty) return;
    File('$shotDir/sweep-report.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync(report.toString());
  });

  for (final b in Brightness.values) {
    for (final (i, (name, steps)) in screens.indexed) {
      final cell =
          '${(i + 1).toString().padLeft(2, '0')}--$name--${b.name}--rtl';
      testWidgets(cell, (tester) async {
        setWindow(tester, smallPhone);
        tester.platformDispatcher
          ..textScaleFactorTestValue = 2.0
          ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
            boldText: true,
          );
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final handle = tester.ensureSemantics();

        final errors = <String>[];
        final previous = FlutterError.onError;
        FlutterError.onError = (d) {
          // The message plus the widget that caused it ("lib/…:line").
          final where = RegExp(
            r'lib/[^ :]+\.dart:\d+',
          ).firstMatch(d.toString())?.group(0);
          errors.add('${d.exceptionAsString().split('\n').first} at $where');
        };
        try {
          final setup = steps.firstOrNull == 'setup';
          await tester.pumpWidget(
            setup ? testApp(b, home: const SetupRequiredScreen()) : testApp(b),
          );
          await settle(tester);
          for (final step in setup ? const <String>[] : steps) {
            final finder = step.startsWith('tab:')
                ? find.widgetWithText(Tab, step.substring(4))
                : step.startsWith('nav:')
                ? find.text(step.substring(4)).last
                : find.text(step).first;
            if (!step.contains(':') && find.text(step).evaluate().isEmpty) {
              // Lazily built rows below the fold at 200% text.
              await tester.scrollUntilVisible(
                find.text(step),
                200,
                scrollable: find.byType(Scrollable).first,
              );
            }
            await tester.ensureVisible(finder);
            await settle(tester);
            await tester.tap(finder);
            await settle(tester);
          }
          await capture(tester, cell);

          final findings = <String>[];
          for (final (label, g) in [
            ('target-size', androidTapTargetGuideline),
            ('target-label', labeledTapTargetGuideline),
            ('contrast', textContrastGuideline),
          ]) {
            final r = await g.evaluate(tester);
            if (!r.passed) findings.add('[$label] ${r.reason}');
          }
          report.writeln('== $cell');
          for (final e in errors.toSet()) {
            report.writeln('[layout] $e');
          }
          findings.forEach(report.writeln);
          expect([...errors.toSet(), ...findings], isEmpty, reason: cell);
        } finally {
          FlutterError.onError = previous;
          handle.dispose();
        }
      });
    }
  }
}
