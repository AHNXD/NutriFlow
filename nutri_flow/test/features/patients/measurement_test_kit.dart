import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/measurement_kind.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/widgets/buttons.dart';

import '../../support/fake_data.dart' show FakePatientRepository;

final AppLocalizations ar = lookupAppLocalizations(const Locale('ar'));

/// The patient fakes behind the app under test.
FakePatientRepository patientsOf(WidgetTester tester) =>
    ProviderScope.containerOf(
          tester.element(find.byType(Scaffold).first),
        ).read(patientRepositoryProvider)
        as FakePatientRepository;

/// The text field of a measurement in the sheet.
Finder valueField(MeasurementKind k) => find.descendant(
  of: find.byKey(ValueKey('measure-${k.column}')),
  matching: find.byType(TextField),
);

Finder customField(String id) => find.descendant(
  of: find.byKey(ValueKey('measure-custom-$id')),
  matching: find.byType(TextField),
);

/// The button labelled [label] (its enabled state is onPressed != null).
InkButton buttonLabelled(WidgetTester tester, String label) =>
    tester.widget<InkButton>(
      find.ancestor(of: find.text(label), matching: find.byType(InkButton)),
    );

Future<void> typeInto(WidgetTester tester, Finder field, String text) async {
  await tester.ensureVisible(field);
  await tester.pump();
  await tester.enterText(field, text);
  await tester.pump();
}
