import 'package:flutter/material.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/models/plan_targets.dart';
import 'package:nutri_flow/core/nutrition/body_metrics.dart';
import 'package:nutri_flow/features/calculator/calculator_screen.dart';
import 'package:nutri_flow/features/library/library_screen.dart';
import 'package:nutri_flow/features/patients/measurements_screen.dart';
import 'package:nutri_flow/features/patients/patient_form_sheet.dart';
import 'package:nutri_flow/features/patients/patient_profile_screen.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_export_sheet.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_preview_screen.dart';
import 'package:nutri_flow/features/plan_builder/plan_builder_screen.dart';
import 'package:nutri_flow/features/plans/new_plan_sheet.dart';
import 'package:nutri_flow/features/settings/settings_screen.dart';
import 'package:nutri_flow/routing/library_kind.dart';
import 'package:nutri_flow/widgets/food/food_sheets.dart';

/// Every v2 navigation lives here, so screens never import each other.

Route<T> inkRoute<T>(WidgetBuilder builder) =>
    MaterialPageRoute<T>(builder: builder);

Future<void> openPlan(BuildContext context, String planId) => Navigator.of(
  context,
  rootNavigator: true,
).push(inkRoute((_) => PlanBuilderScreen(planId: planId)));

Future<void> openPatient(BuildContext context, String patientId) =>
    Navigator.of(
      context,
      rootNavigator: true,
    ).push(inkRoute((_) => PatientProfileScreen(patientId: patientId)));

/// Adds a patient record, then opens their profile.
Future<void> openNewPatient(BuildContext context) async {
  final created = await showPatientFormSheet(context);
  if (created != null && context.mounted) {
    await openPatient(context, created.id);
  }
}

/// A patient's measurements over the visits: a table and a chart per
/// measurement.
Future<void> openMeasurements(BuildContext context, String patientId) =>
    Navigator.of(
      context,
      rootNavigator: true,
    ).push(inkRoute((_) => MeasurementsScreen(patientId: patientId)));

/// From a patient, the calculator starts from their record (sex, age) and
/// their latest measured weight and height (each from its own latest
/// visit; the height falls back to the record), and "Use in a plan"
/// plans for them.
Future<void> openCalculator(
  BuildContext context, {
  Patient? patient,
  DatedValue? latestWeight,
  DatedValue? latestHeight,
}) => Navigator.of(context, rootNavigator: true).push(
  inkRoute(
    (_) => CalculatorScreen(
      patient: patient,
      latestWeight: latestWeight,
      latestHeight: latestHeight,
    ),
  ),
);

/// The plan builder as a widget, for container transforms.
Widget planBuilderFor(String planId) => PlanBuilderScreen(planId: planId);

/// Export: the design and colour are chosen first, in the export sheet;
/// only its Generate saves them and opens the preview, which builds the
/// file. Closing the sheet saves and builds nothing.
Future<void> openPdf(BuildContext context, String planId) async {
  final generate = await showPdfExportSheet(context, planId: planId);
  if (!generate || !context.mounted) return;
  await Navigator.of(
    context,
    rootNavigator: true,
  ).push(inkRoute<void>((_) => PdfPreviewScreen(planId: planId)));
}

Future<void> openSettings(BuildContext context) => Navigator.of(
  context,
  rootNavigator: true,
).push(inkRoute((_) => const SettingsScreen()));

Future<void> openLibrary(BuildContext context, LibraryKind kind) =>
    Navigator.of(
      context,
      rootNavigator: true,
    ).push(inkRoute((_) => LibraryScreen(kind: kind)));

/// New plan sheet; on create, opens the plan builder.
Future<void> openNewPlan(
  BuildContext context, {
  bool newPatient = false,
  String? patientId,
  PlanTargets? targets,
}) async {
  final id = await showNewPlanSheet(
    context,
    newPatient: newPatient,
    patientId: patientId,
    targets: targets,
  );
  if (id != null && context.mounted) await openPlan(context, id);
}

Future<void> openNewFood(BuildContext context) => showFoodFormSheet(context);
