import 'package:animations/animations.dart';
import 'package:flutter/material.dart';

import 'screens/calculator/calculator_screen.dart';
import 'screens/food_bank/food_sheets.dart';
import 'screens/library/library_screen.dart';
import 'screens/patients/patient_profile_screen.dart';
import 'screens/pdf/pdf_preview_screen.dart';
import 'screens/plan_builder/plan_builder_screen.dart';
import 'screens/plans/new_plan_sheet.dart';
import 'screens/settings/settings_screen.dart';
import 'theme/ink_tokens.dart';

/// Every v2 navigation lives here, so screens never import each other.

Route<T> inkRoute<T>(WidgetBuilder builder) =>
    MaterialPageRoute<T>(builder: builder);

Future<void> openPlan(BuildContext context, String planId) => Navigator.of(
  context,
  rootNavigator: true,
).push(inkRoute((_) => PlanBuilderScreen(planId: planId)));

Future<void> openPatient(BuildContext context, String patientKey) =>
    Navigator.of(
      context,
      rootNavigator: true,
    ).push(inkRoute((_) => PatientProfileScreen(patientKey: patientKey)));

/// [patientName] carries through to "Use in a plan".
Future<void> openCalculator(BuildContext context, {String? patientName}) =>
    Navigator.of(
      context,
      rootNavigator: true,
    ).push(inkRoute((_) => CalculatorScreen(patientName: patientName)));

/// The plan builder as a widget, for container transforms.
Widget planBuilderFor(String planId) => PlanBuilderScreen(planId: planId);

Future<void> openPdf(BuildContext context, String planId) => Navigator.of(
  context,
  rootNavigator: true,
).push(inkRoute((_) => PdfPreviewScreen(planId: planId)));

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
  String? patientName,
  String? notes,
}) async {
  final id = await showNewPlanSheet(
    context,
    newPatient: newPatient,
    patientName: patientName,
    notes: notes,
  );
  if (id != null && context.mounted) await openPlan(context, id);
}

Future<void> openNewFood(BuildContext context) => showFoodFormSheet(context);

/// A list item that opens into its page: the item's card grows into the
/// page (container transform). Reduced motion: the page simply appears.
class InkOpen extends StatelessWidget {
  const InkOpen({
    super.key,
    required this.closed,
    required this.open,
    this.radius = InkSpace.cardRadius,
    this.closedColor,
  });

  /// Builds the item; call the callback to open.
  final Widget Function(BuildContext, VoidCallback open) closed;
  final WidgetBuilder open;
  final BorderRadius radius;
  final Color? closedColor;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    return OpenContainer<void>(
      useRootNavigator: true,
      transitionType: ContainerTransitionType.fadeThrough,
      transitionDuration: context.motionFor(context.motion.open),
      closedElevation: 0,
      openElevation: 0,
      closedColor: closedColor ?? c.surface,
      openColor: c.canvas,
      middleColor: c.canvas,
      closedShape: RoundedRectangleBorder(borderRadius: radius),
      tappable: false,
      // During the transition the container draws the closed item outside
      // any Material, and its InkWell would throw ("No Material widget
      // found") — a red frame on every open and close. A transparent
      // Material here gives it one wherever it is drawn.
      closedBuilder: (context, action) => Material(
        type: MaterialType.transparency,
        child: closed(context, action),
      ),
      openBuilder: (context, _) => open(context),
    );
  }
}
