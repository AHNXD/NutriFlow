import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/data/providers/paged_list.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/data/repositories/list_page.dart';
import 'package:nutri_flow/data/repositories/patient_list_entry.dart';
import 'package:nutri_flow/features/patients/patients_screen.dart';
import 'package:nutri_flow/routing/app_shell.dart';
import 'package:nutri_flow/widgets/controls.dart';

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

/// Five patients, by name «أ» to «ج»; pages can be held back or fail.
class _FivePatients extends FakePatientRepository {
  _FivePatients({this.none = false}) : super(const FakeBehaviour());

  final bool none;

  /// While set, page 1 waits for it.
  Completer<void>? holdSecondPage;

  /// Page 1 fails.
  bool secondPageFails = false;

  final asked = <({String query, PatientGoal? goal, int page})>[];

  @override
  Future<List<Patient>> fetchAll() async => [
    if (!none) ...const [
      Patient(id: 'a', fullName: 'أحمد', goal: PatientGoal.lose),
      Patient(id: 'b', fullName: 'باسل', goal: PatientGoal.gain),
      Patient(id: 'c', fullName: 'بشرى'),
      Patient(id: 'd', fullName: 'تيماء'),
      Patient(id: 'e', fullName: 'جود', goal: PatientGoal.lose),
    ],
  ];

  @override
  Future<ListPage<PatientListEntry>> fetchPage({
    String query = '',
    PatientGoal? goal,
    bool runningOnly = false,
    bool newestFirst = false,
    int page = 0,
    int pageSize = 50,
    DateTime? now,
  }) async {
    if (!newestFirst) asked.add((query: query, goal: goal, page: page));
    if (page == 1) {
      await holdSecondPage?.future;
      if (secondPageFails) {
        throw Exception('SocketException: Failed host lookup');
      }
    }
    return await super.fetchPage(
      query: query,
      goal: goal,
      runningOnly: runningOnly,
      newestFirst: newestFirst,
      page: page,
      pageSize: pageSize,
      now: now,
    );
  }
}

/// The patients screen over [repo], two patients a page.
Future<void> _open(WidgetTester tester, FakePatientRepository repo) async {
  setWindow(tester, phone);
  setLook(tester);
  await tester.pumpWidget(
    inkApp(
      home: const Scaffold(body: PatientsScreen()),
      overrides: [
        patientRepositoryProvider.overrideWithValue(repo),
        listPageSizeProvider.overrideWithValue(2),
      ],
    ),
  );
  await settleInk(tester);
}

Future<void> _showMore(WidgetTester tester) async {
  await tester.ensureVisible(find.text('عرض المزيد'));
  await tester.tap(find.text('عرض المزيد'));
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
    await expectLater(
      container.read(patientPageProvider.notifier).refresh(),
      throwsException,
    );
    await settleInk(tester);

    expect(find.text('سارة أحمد'), findsOneWidget, reason: 'stale list kept');
    expect(find.text('تعذّر تحديث المرضى'), findsOneWidget);
  });

  testWidgets('the first page shows; "show more" appends the next', (
    tester,
  ) async {
    await _open(tester, _FivePatients());
    expect(find.text('أحمد'), findsOneWidget);
    expect(find.text('باسل'), findsOneWidget);
    expect(find.text('بشرى'), findsNothing, reason: 'not loaded yet');

    await _showMore(tester);
    await settleInk(tester);

    for (final name in ['أحمد', 'باسل', 'بشرى', 'تيماء']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('جود'), findsNothing);
  });

  testWidgets('search and filters are asked of the server', (tester) async {
    final repo = _FivePatients();
    await _open(tester, repo);

    await tester.enterText(find.byType(TextField), 'جود');
    await settleInk(tester);
    expect(repo.asked.last, (query: 'جود', goal: null, page: 0));
    expect(find.text('جود'), findsWidgets, reason: 'on a later page before');
    expect(find.text('أحمد'), findsNothing);

    await tester.tap(find.widgetWithText(InkChip, 'نزول الوزن'));
    await settleInk(tester);
    expect(repo.asked.last, (query: 'جود', goal: PatientGoal.lose, page: 0));
  });

  testWidgets('a page that lands after the search changed is dropped', (
    tester,
  ) async {
    final repo = _FivePatients()..holdSecondPage = Completer<void>();
    await _open(tester, repo);

    await _showMore(tester);
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'أحمد');
    await settleInk(tester);

    repo.holdSecondPage!.complete();
    await settleInk(tester);

    expect(find.text('أحمد'), findsWidgets);
    for (final name in ['باسل', 'بشرى', 'تيماء']) {
      expect(
        find.text(name),
        findsNothing,
        reason: 'page 1 of the old search is not appended',
      );
    }
  });

  testWidgets('no patients at all is not the same as no match', (tester) async {
    await _open(tester, _FivePatients(none: true));
    expect(find.text('لا مرضى بعد.'), findsOneWidget);

    await _open(tester, _FivePatients());
    await tester.enterText(find.byType(TextField), 'غير موجود');
    await settleInk(tester);
    expect(find.text('لا نتائج لـ «غير موجود».'), findsOneWidget);
    expect(find.text('لا مرضى بعد.'), findsNothing);

    await tester.tap(find.text('عرض الكل'));
    await settleInk(tester);
    expect(find.text('أحمد'), findsOneWidget);
    expect(find.text('غير موجود'), findsNothing, reason: 'search cleared');
  });

  testWidgets('a next page that fails is said, and the list stays', (
    tester,
  ) async {
    final repo = _FivePatients()..secondPageFails = true;
    await _open(tester, repo);

    await _showMore(tester);
    await settleInk(tester);

    expect(find.textContaining('تعذّر تحميل المزيد.'), findsOneWidget);
    expect(find.text('أحمد'), findsOneWidget);
    expect(find.text('باسل'), findsOneWidget);
  });

  testWidgets('a patient added from elsewhere shows in the list', (
    tester,
  ) async {
    await _open(tester, FakePatientRepository(const FakeBehaviour()));
    expect(find.text('آدم'), findsNothing);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PatientsScreen)),
    );

    // As the patient form does.
    await container
        .read(patientListProvider.notifier)
        .create(const Patient(id: '', fullName: 'آدم'));
    await settleInk(tester);

    expect(find.text('آدم'), findsOneWidget);
  });
}
