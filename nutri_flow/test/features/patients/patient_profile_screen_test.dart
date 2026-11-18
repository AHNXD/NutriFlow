import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/features/patients/patient_profile_screen.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';

import '../../support/app_harness.dart';

final AppLocalizations _ar = lookupAppLocalizations(const Locale('ar'));

void main() {
  setUpAll(loadInkFonts);

  testWidgets('a deleted measurement can be undone', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(home: const PatientProfileScreen(patientId: 'pt-sara')),
    );
    await settleInk(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PatientProfileScreen)),
    );
    List<double?> weights() => [
      for (final m
          in container.read(measurementsProvider('pt-sara')).requireValue)
        m.weightKg,
    ];
    expect(weights(), [84.0, 83.2, 82.5, 81.9, 81.0]);

    final lastDay = fixtureDay(10, 10).add(const Duration(days: 28));
    final bin = find.byTooltip('حذف قياس ${_ar.dayMonth(lastDay)}');
    await tester.scrollUntilVisible(
      bin,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await settleInk(tester);
    await tester.tap(bin);
    await settleInk(tester);
    expect(weights(), [84.0, 83.2, 82.5, 81.9]);

    await tester.tap(find.text('تراجع'));
    await settleInk(tester);
    expect(weights(), [84.0, 83.2, 82.5, 81.9, 81.0]);
  });
}
