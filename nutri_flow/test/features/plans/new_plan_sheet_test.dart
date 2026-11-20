import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_style.dart';
import 'package:nutri_flow/data/providers/dietitian_profile_providers.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/plans/new_plan_sheet.dart';
import 'package:nutri_flow/widgets/controls.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart';

/// The first plan save fails (the network drops), later ones succeed.
class _FirstPlanSaveFails extends FakePlanRepository {
  _FirstPlanSaveFails() : super(const FakeBehaviour());

  var _failed = false;

  @override
  Future<Plan> createPlan(Plan plan) async {
    if (!_failed) {
      _failed = true;
      throw Exception('SocketException: Failed host lookup');
    }
    return await super.createPlan(plan);
  }
}

/// Twenty patients, newest first by creation; the oldest is `pt-19`.
class _ManyPatients extends FakePatientRepository {
  _ManyPatients() : super(const FakeBehaviour());

  @override
  Future<List<Patient>> fetchAll() async => [
    for (var i = 0; i < 20; i++)
      Patient(
        id: 'pt-$i',
        fullName: 'مريض $i',
        createdAt: DateTime(2026, 10, 30 - i),
      ),
  ];
}

/// The patient list cannot be loaded (the plan list still can).
class _PatientsFail extends FakePatientRepository {
  _PatientsFail() : super(const FakeBehaviour());

  @override
  Future<List<Patient>> fetchAll() async =>
      throw Exception('SocketException: Failed host lookup');
}

/// The patient list arrives only when [release] is called.
class _SlowPatients extends FakePatientRepository {
  _SlowPatients() : super(const FakeBehaviour());

  final _gate = Completer<void>();

  void release() => _gate.complete();

  @override
  Future<List<Patient>> fetchAll() async {
    await _gate.future;
    return await super.fetchAll();
  }
}

const _page = Key('page');

/// Opens the sheet for [patientId] (as the calculator does), with
/// [overrides] in place; does not wait for the patient list.
Future<(ProviderContainer, Future<String?>)> _openFor(
  WidgetTester tester,
  String patientId, {
  List<Override> overrides = const [],
}) async {
  setWindow(tester, phone);
  setLook(tester);
  await tester.pumpWidget(
    inkApp(
      home: const Scaffold(body: SizedBox(key: _page)),
      overrides: overrides,
    ),
  );
  final page = tester.element(find.byKey(_page));
  final container = ProviderScope.containerOf(page);
  final result = showNewPlanSheet(page, patientId: patientId);
  await settleInk(tester);
  return (container, result);
}

/// Opens the sheet for a new patient over a blank page, lists loaded.
Future<(ProviderContainer, Future<String?>)> _openSheet(
  WidgetTester tester, {
  List<Override> overrides = const [],
}) async {
  setWindow(tester, phone);
  setLook(tester);
  // A real page under the sheet: its Scaffold presents the snackbars.
  await tester.pumpWidget(
    inkApp(
      home: const Scaffold(body: SizedBox(key: _page)),
      overrides: overrides,
    ),
  );
  final page = tester.element(find.byKey(_page));
  final container = ProviderScope.containerOf(page);
  await container.read(patientListProvider.future);
  final result = showNewPlanSheet(page, newPatient: true);
  await settleInk(tester);
  return (container, result);
}

Finder _stepperField(String label) => find.descendant(
  of: find.widgetWithText(InkStepper, label),
  matching: find.byType(TextField),
);

void main() {
  setUpAll(loadInkFonts);

  testWidgets('a preselected patient outside the first twelve is shown '
      'selected', (tester) async {
    await _openFor(
      tester,
      'pt-19',
      overrides: [patientRepositoryProvider.overrideWithValue(_ManyPatients())],
    );

    final chip = find.widgetWithText(InkChip, 'مريض 19');
    expect(chip, findsOneWidget);
    expect(tester.widget<InkChip>(chip).selected, isTrue);
  });

  testWidgets('a name typed while the patient list is unavailable is not '
      'linked to the preselected patient', (tester) async {
    final (container, result) = await _openFor(
      tester,
      'pt-sara',
      overrides: [patientRepositoryProvider.overrideWithValue(_PatientsFail())],
    );

    await tester.enterText(find.byType(TextField).first, 'خالد عمر');
    await settleInk(tester);
    await tester.tap(find.text('إنشاء الخطة'));
    await settleInk(tester);
    final planId = await result;

    final plan = _storedPlans(container).singleWhere((p) => p.id == planId);
    expect(plan.patientName, 'خالد عمر');
    expect(plan.patientId, isNot('pt-sara'));
  });

  testWidgets('a name typed before the patient list loads stays in view '
      'once it does', (tester) async {
    final slow = _SlowPatients();
    await _openFor(
      tester,
      'pt-sara',
      overrides: [patientRepositoryProvider.overrideWithValue(slow)],
    );

    await tester.enterText(find.byType(TextField).first, 'خالد عمر');
    await settleInk(tester);
    slow.release();
    await settleInk(tester);

    // The typed name is who the plan is for: it stays visible, not hidden
    // behind patient chips with none selected.
    expect(find.text('خالد عمر'), findsOneWidget);
    expect(find.widgetWithText(InkChip, 'سارة أحمد'), findsNothing);
  });

  testWidgets('a plan that fails to save, tried again, adds the new patient '
      'once', (tester) async {
    final (container, result) = await _openSheet(
      tester,
      overrides: [
        planRepositoryProvider.overrideWithValue(_FirstPlanSaveFails()),
      ],
    );
    final before = container.read(patientListProvider).requireValue.length;

    await tester.enterText(find.byType(TextField).first, 'عمر يوسف');
    await settleInk(tester);
    await tester.tap(find.text('إنشاء الخطة'));
    await settleInk(tester);
    expect(find.text('إنشاء الخطة'), findsOneWidget, reason: 'still open');

    await tester.tap(find.text('إنشاء الخطة'));
    await settleInk(tester);
    final planId = await result;

    final patients = container.read(patientListProvider).requireValue;
    expect(patients, hasLength(before + 1));
    final omar = patients.singleWhere((p) => p.fullName == 'عمر يوسف');
    final plan = _storedPlans(container).singleWhere((p) => p.id == planId);
    expect(plan.patientId, omar.id);
  });

  testWidgets('a name changed after a failed save is a different patient', (
    tester,
  ) async {
    final (container, result) = await _openSheet(
      tester,
      overrides: [
        planRepositoryProvider.overrideWithValue(_FirstPlanSaveFails()),
      ],
    );

    await tester.enterText(find.byType(TextField).first, 'عمر يوسف');
    await settleInk(tester);
    await tester.tap(find.text('إنشاء الخطة'));
    await settleInk(tester);
    await tester.enterText(find.byType(TextField).first, 'عمر يوسف الخطيب');
    await settleInk(tester);
    await tester.tap(find.text('إنشاء الخطة'));
    await settleInk(tester);
    final planId = await result;

    final patients = container.read(patientListProvider).requireValue;
    final plan = _storedPlans(container).singleWhere((p) => p.id == planId);
    final linked = patients.singleWhere((p) => p.id == plan.patientId);
    expect(linked.fullName, 'عمر يوسف الخطيب');
  });

  group('the name printed on the plan', () {
    Future<Plan> create(WidgetTester tester, {required bool profile}) async {
      final (container, result) = await _openSheet(
        tester,
        overrides: [
          if (!profile)
            dietitianProfileRepositoryProvider.overrideWithValue(
              FakeProfileRepository(const FakeBehaviour(noProfile: true)),
            ),
        ],
      );
      await tester.enterText(find.byType(TextField).first, 'عمر يوسف');
      await settleInk(tester);
      await tester.tap(find.text('إنشاء الخطة'));
      await settleInk(tester);
      final planId = await result;
      return _storedPlans(container).singleWhere((p) => p.id == planId);
    }

    testWidgets("is the profile's, and cannot be edited", (tester) async {
      // Only the patient's name can be typed: no field for the dietitian.
      final (_, _) = await _openSheet(tester);
      final shown = find.textContaining('د. لينا مراد', findRichText: true);
      expect(shown, findsOneWidget);
      expect(
        find.ancestor(of: shown, matching: find.byType(TextField)),
        findsNothing,
      );
      Navigator.of(tester.element(find.byType(TextField).first)).pop();
      await settleInk(tester);

      final plan = await create(tester, profile: true);
      expect(plan.dietitianName, 'د. لينا مراد');
    });

    testWidgets("without a profile it is the account's name", (tester) async {
      final plan = await create(tester, profile: false);
      expect(plan.dietitianName, 'لينا مراد (حساب)');
    });
  });

  testWidgets('a cleared plan length blocks creating instead of saving '
      'a length nobody chose', (tester) async {
    final (container, _) = await _openSheet(tester);
    final before = _storedPlans(container).length;

    await tester.enterText(find.byType(TextField).first, 'عمر يوسف');
    await tester.ensureVisible(find.text('مدة أخرى'));
    await tester.tap(find.text('مدة أخرى'));
    await settleInk(tester);
    await tester.ensureVisible(_stepperField('عدد الأيام'));
    await tester.enterText(_stepperField('عدد الأيام'), '');
    await settleInk(tester);
    expect(find.text('المدة يوم واحد على الأقل.'), findsOneWidget);

    await tester.tap(find.text('إنشاء الخطة'));
    await settleInk(tester);

    expect(find.text('إنشاء الخطة'), findsOneWidget, reason: 'still open');
    expect(_storedPlans(container), hasLength(before));
  });

  testWidgets('fasting with no hours blocks creating', (tester) async {
    final (container, _) = await _openSheet(tester);
    final before = _storedPlans(container).length;

    await tester.enterText(find.byType(TextField).first, 'عمر يوسف');
    await tester.ensureVisible(find.text('صيام متقطع'));
    await tester.tap(find.text('صيام متقطع'));
    await settleInk(tester);
    await tester.ensureVisible(_stepperField('ساعات الصيام'));
    await tester.enterText(_stepperField('ساعات الصيام'), '');
    await settleInk(tester);
    expect(find.text('ساعات الصيام ساعة واحدة على الأقل.'), findsOneWidget);

    await tester.tap(find.text('إنشاء الخطة'));
    await settleInk(tester);

    expect(find.text('إنشاء الخطة'), findsOneWidget, reason: 'still open');
    expect(_storedPlans(container), hasLength(before));
  });

  group('the plan style', () {
    Future<Plan> create(WidgetTester tester, {String? style}) async {
      final (container, result) = await _openSheet(tester);
      await tester.enterText(find.byType(TextField).first, 'عمر يوسف');
      await settleInk(tester);
      if (style != null) {
        await tester.ensureVisible(find.text(style));
        await tester.tap(find.text(style));
        await settleInk(tester);
      }
      await tester.tap(find.text('إنشاء الخطة'));
      await settleInk(tester);
      final planId = await result;
      return _storedPlans(container).singleWhere((p) => p.id == planId);
    }

    testWidgets('is recipes unless chosen', (tester) async {
      final plan = await create(tester);
      expect(plan.style, PlanStyle.recipes);
    });

    testWidgets('chosen is the one saved, and says what it means', (
      tester,
    ) async {
      final (_, _) = await _openSheet(tester);
      expect(
        find.text('الوجبات أطباق: وصفات من بنكك أو مكتوبة بيدك.'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('حصص'));
      await tester.tap(find.text('حصص'));
      await settleInk(tester);
      expect(
        find.text(
          'الوجبات حصص من البدائل: '
          'عدد من الحصص من مجموعة غذائية، أو صنف محدد.',
        ),
        findsOneWidget,
      );
      Navigator.of(tester.element(find.byType(TextField).first)).pop();
      await settleInk(tester);

      for (final (label, style) in [
        ('حصص', PlanStyle.portions),
        ('مختلطة', PlanStyle.mixed),
      ]) {
        final plan = await create(tester, style: label);
        expect(plan.style, style, reason: label);
      }
    });
  });
}

/// The plans as the (fake) server stores them now.
List<Plan> _storedPlans(ProviderContainer container) =>
    (container.read(planRepositoryProvider) as FakePlanRepository).plans;
