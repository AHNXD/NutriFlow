import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/home/home_screen.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart';

/// Patients cannot be read; plans can.
class _PatientsOffline extends FakePatientRepository {
  _PatientsOffline() : super(const FakeBehaviour());

  @override
  Future<List<Patient>> fetchAll() async =>
      throw Exception('SocketException: Failed host lookup');
}

/// Plans load once, then the network drops.
class _PlansGoOffline extends FakePlanRepository {
  _PlansGoOffline() : super(const FakeBehaviour());

  bool offline = false;

  @override
  Future<List<Plan>> fetchPlans() async {
    if (offline) throw Exception('SocketException: Failed host lookup');
    return await super.fetchPlans();
  }
}

final _now = DateTime(2026, 11, 12, 10);

void main() {
  setUpAll(loadInkFonts);

  testWidgets('patients that failed to load are not shown as none', (
    tester,
  ) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(
        home: Scaffold(body: HomeScreen(now: _now)),
        overrides: [
          patientRepositoryProvider.overrideWithValue(_PatientsOffline()),
        ],
      ),
    );
    await settleInk(tester);
    expect(find.text('قيد التنفيذ'), findsOneWidget, reason: 'plans loaded');
    expect(find.text('لا مرضى بعد'), findsNothing);
    expect(find.text('تعذّر تحميل المرضى'), findsOneWidget);
  });

  testWidgets('a failed refresh keeps the loaded plans on screen', (
    tester,
  ) async {
    setWindow(tester, phone);
    setLook(tester);
    final plans = _PlansGoOffline();
    await tester.pumpWidget(
      inkApp(
        home: Scaffold(body: HomeScreen(now: _now)),
        overrides: [planRepositoryProvider.overrideWithValue(plans)],
      ),
    );
    await settleInk(tester);
    expect(find.text('قيد التنفيذ'), findsOneWidget);

    plans.offline = true;
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );
    await container.read(planListProvider.notifier).refresh();
    await settleInk(tester);

    expect(find.text('قيد التنفيذ'), findsOneWidget, reason: 'stale content');
    expect(find.text('تعذّر تحديث الخطط'), findsOneWidget);
    expect(find.text('تعذّر تحميل الخطط'), findsNothing);
  });
}
