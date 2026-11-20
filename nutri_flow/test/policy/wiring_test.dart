import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_style.dart';
import 'package:nutri_flow/core/models/plan_targets.dart';
import 'package:nutri_flow/data/providers/patient_entries.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_preview_providers.dart';
import 'package:nutri_flow/features/plans/new_plan_sheet.dart';

import '../support/app_harness.dart';
import '../support/fake_data.dart';

/// The v2 screens on the new backend fields: patient records, plan
/// targets, and the PDF request's palette.
void main() {
  setUpAll(loadInkFonts);

  test(
    'plans join their patient by id; a legacy unlinked plan joins by name',
    () {
      const sara = Patient(id: 'a', fullName: 'سارة أحمد');
      const omar = Patient(id: 'b', fullName: 'عمر');
      final plans = [
        Plan(
          id: '1',
          patientName: 'سارة أحمد',
          dietitianName: 'د',
          patientId: 'a',
          createdAt: DateTime(2026, 11),
        ),
        Plan(
          id: '2',
          patientName: ' سارة أحمد ',
          dietitianName: 'د',
          createdAt: DateTime(2026, 11, 5),
        ),
        const Plan(id: '3', patientName: 'غريب', dietitianName: 'د'),
      ];
      final entries = joinPatients([sara, omar], plans);
      final s = entries.firstWhere((e) => e.id == 'a');
      expect(s.plans.map((p) => p.id), ['2', '1']); // newest first
      expect(entries.firstWhere((e) => e.id == 'b').plans, isEmpty);
    },
  );

  testWidgets(
    'a new name in the new-plan sheet creates a linked patient record',
    (tester) async {
      setWindow(tester, phone);
      setLook(tester);
      await tester.pumpWidget(inkApp(home: const SizedBox()));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SizedBox)),
      );
      await container.read(patientListProvider.future);
      final context = tester.element(find.byType(SizedBox));
      final result = showNewPlanSheet(
        context,
        newPatient: true,
        targets: const PlanTargets(
          kcal: 1900,
          proteinG: 130,
          carbG: 200,
          fatG: 63,
        ),
      );
      await settleInk(tester);
      await tester.enterText(find.byType(TextField).first, 'عمر يوسف');
      await settleInk(tester);
      await tester.tap(find.text('إنشاء الخطة'));
      await settleInk(tester);
      expect(
        find.text('إنشاء الخطة'),
        findsNothing,
        reason: 'the sheet closed',
      );
      final planId = await result;
      final patients = container.read(patientListProvider).value!;
      final omar = patients.singleWhere((p) => p.fullName == 'عمر يوسف');
      final plan = _storedPlans(container).singleWhere((p) => p.id == planId);
      expect(plan.patientId, omar.id);
      expect(
        (
          plan.targetKcal,
          plan.targetProteinG,
          plan.targetCarbG,
          plan.targetFatG,
        ),
        (1900, 130, 200, 63),
      );
      expect(
        plan.generalNotes,
        isNull,
      ); // targets are no longer written as text
    },
  );

  testWidgets('a plan made in the portions style is stored in it', (
    tester,
  ) async {
    setWindow(tester, const Size(430, 1600));
    setLook(tester);
    await tester.pumpWidget(inkApp(home: const SizedBox()));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SizedBox)),
    );
    await container.read(patientListProvider.future);
    final result = showNewPlanSheet(
      tester.element(find.byType(SizedBox)),
      newPatient: true,
    );
    await settleInk(tester);
    await tester.enterText(find.byType(TextField).first, 'عمر يوسف');
    await tester.ensureVisible(find.text('حصص'));
    await tester.tap(find.text('حصص'));
    await settleInk(tester);
    await tester.tap(find.text('إنشاء الخطة'));
    await settleInk(tester);
    final planId = (await result)!;
    final plan = _storedPlans(container).singleWhere((p) => p.id == planId);
    expect(plan.style, PlanStyle.portions);
  });

  testWidgets('the PDF request names the plan being previewed', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    final pdf = FakePdfExportService(const FakeBehaviour());
    await tester.pumpWidget(
      inkApp(
        home: const SizedBox(),
        overrides: [pdfExportServiceProvider.overrideWithValue(pdf)],
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SizedBox)),
    );
    await tester.runAsync(
      () => container.read(pdfPreviewProvider(samplePlanId).future),
    );
    expect(pdf.lastPlanId, samplePlanId);
  });
}

/// The plans as the (fake) server stores them now.
List<Plan> _storedPlans(ProviderContainer container) =>
    (container.read(planRepositoryProvider) as FakePlanRepository).plans;
