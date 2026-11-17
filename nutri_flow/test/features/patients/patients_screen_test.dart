import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/features/patients/patients_screen.dart';
import 'package:nutri_flow/routing/app_shell.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart';

/// Patients load once, then the network drops.
class _PatientsGoOffline extends FakePatientRepository {
  _PatientsGoOffline() : super(const FakeBehaviour());

  bool offline = false;

  @override
  Future<List<Patient>> fetchAll() async {
    if (offline) throw Exception('SocketException: Failed host lookup');
    return await super.fetchAll();
  }
}

void main() {
  setUpAll(loadInkFonts);

  testWidgets('a failed refresh keeps the list and says it failed', (
    tester,
  ) async {
    setWindow(tester, phone);
    setLook(tester);
    final repo = _PatientsGoOffline();
    await tester.pumpWidget(
      inkApp(
        home: const AppShell(initial: AppTab.patients),
        overrides: [patientRepositoryProvider.overrideWithValue(repo)],
      ),
    );
    await settleInk(tester);
    expect(find.text('سارة أحمد'), findsOneWidget);

    repo.offline = true;
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PatientsScreen)),
    );
    await container.read(patientListProvider.notifier).refresh();
    await settleInk(tester);

    expect(find.text('سارة أحمد'), findsOneWidget, reason: 'stale list kept');
    expect(find.text('تعذّر تحديث المرضى'), findsOneWidget);
  });
}
