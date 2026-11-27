import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/measurement_field.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/models/patient_measurement.dart';
import 'package:nutri_flow/data/providers/paged_list.dart';
import 'package:nutri_flow/data/repositories/list_page.dart';
import 'package:nutri_flow/data/repositories/patient_list_entry.dart';
import 'package:nutri_flow/data/repositories/patient_repository.dart';
import 'package:nutri_flow/services/supabase_client.dart';

final patientRepositoryProvider = Provider<PatientRepository>(
  (ref) => PatientRepository(ref.watch(supabaseClientProvider)),
);

/// Every patient record, whole (one row per person the clinic sees, read
/// in chunks). For picking a patient and opening one; a list of patients
/// to browse pages through [patientPageProvider] instead, which also
/// brings each patient's plan summary without loading their plans.
final patientListProvider =
    AsyncNotifierProvider<PatientListNotifier, List<Patient>>(
      PatientListNotifier.new,
    );

class PatientListNotifier extends AsyncNotifier<List<Patient>> {
  PatientRepository get _repository => ref.read(patientRepositoryProvider);

  @override
  Future<List<Patient>> build() => _repository.fetchAll();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_repository.fetchAll);
  }

  Future<Patient> create(Patient patient) async {
    final created = await _repository.create(patient);
    _apply((current) => [...current, created]);
    patientPagesChanged(ref);
    return created;
  }

  Future<Patient> updatePatient(Patient patient) async {
    final updated = await _repository.update(patient);
    patientPagesChanged(ref);
    _apply(
      (current) => [
        for (final p in current)
          if (p.id == updated.id) updated else p,
      ],
    );
    return updated;
  }

  Future<void> delete(String id) async {
    await _repository.delete(id);
    patientPagesChanged(ref);
    _apply(
      (current) => [
        for (final p in current)
          if (p.id != id) p,
      ],
    );
  }

  /// Applies a saved change to the loaded list. With no list loaded (the
  /// first fetch failed or is still running) there is nothing to patch:
  /// the list is fetched again, so it never shows the changed row as if
  /// it were all there is.
  void _apply(List<Patient> Function(List<Patient>) change) {
    final current = state.valueOrNull;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    state = AsyncData(change(current));
  }
}

/// The patients list's search text and filters.
@immutable
class PatientPageQuery {
  const PatientPageQuery({
    this.search = '',
    this.goal,
    this.runningOnly = false,
  });

  final String search;
  final PatientGoal? goal;

  /// Only patients with a plan running today.
  final bool runningOnly;

  /// Neither searched nor filtered: an empty answer means no patients.
  bool get isEverything => search.isEmpty && goal == null && !runningOnly;

  PatientPageQuery copyWith({String? search}) => PatientPageQuery(
    search: search ?? this.search,
    goal: goal,
    runningOnly: runningOnly,
  );

  @override
  bool operator ==(Object other) =>
      other is PatientPageQuery &&
      other.search == search &&
      other.goal == goal &&
      other.runningOnly == runningOnly;

  @override
  int get hashCode => Object.hash(search, goal, runningOnly);
}

final patientPageQueryProvider = StateProvider<PatientPageQuery>(
  (ref) => const PatientPageQuery(),
);

/// The patients list, paged on the server (`list_patients`): the first
/// page for the current query, by name, more on [PagedListLoader.loadMore].
final AutoDisposeAsyncNotifierProvider<
  PatientPageNotifier,
  PagedList<PatientListEntry>
>
patientPageProvider =
    AsyncNotifierProvider.autoDispose<
      PatientPageNotifier,
      PagedList<PatientListEntry>
    >(PatientPageNotifier.new);

class PatientPageNotifier
    extends AutoDisposeAsyncNotifier<PagedList<PatientListEntry>>
    with PagedListLoader<PatientListEntry> {
  @override
  Future<PagedList<PatientListEntry>> build() {
    ref
      ..watch(patientRepositoryProvider)
      ..watch(patientPageQueryProvider);
    return firstPage();
  }

  @override
  Future<({List<PatientListEntry> items, int total})> fetchPage(
    int page,
  ) async {
    final q = ref.read(patientPageQueryProvider);
    final result = await ref
        .read(patientRepositoryProvider)
        .fetchPage(
          query: q.search,
          goal: q.goal,
          runningOnly: q.runningOnly,
          page: page,
          pageSize: ref.read(listPageSizeProvider),
        );
    return (items: result.items, total: result.total);
  }

  @override
  String idOf(PatientListEntry item) => item.id;

  /// Reloads from the first page. The rows shown stay until it arrives;
  /// throws when it failed (the list then carries the error).
  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }
}

/// How many patients there are, and the few seen most recently (newest
/// plan, else when added): one short page, never the whole list.
final AutoDisposeFutureProvider<ListPage<PatientListEntry>>
recentPatientsProvider = FutureProvider.autoDispose<ListPage<PatientListEntry>>(
  (ref) => ref
      .watch(patientRepositoryProvider)
      .fetchPage(newestFirst: true, pageSize: 6),
);

/// After a patient or a plan was saved or deleted: the paged patient
/// lists read again (names, counts and plan summaries may have changed).
void patientPagesChanged(Ref<Object?> ref) => ref
  ..invalidate(patientPageProvider)
  ..invalidate(recentPatientsProvider);

/// One patient's measurements, oldest first ([PatientMeasurement.compare]).
final AsyncNotifierProviderFamily<
  MeasurementsNotifier,
  List<PatientMeasurement>,
  String
>
measurementsProvider =
    AsyncNotifierProvider.family<
      MeasurementsNotifier,
      List<PatientMeasurement>,
      String
    >(MeasurementsNotifier.new);

class MeasurementsNotifier
    extends FamilyAsyncNotifier<List<PatientMeasurement>, String> {
  PatientRepository get _repository => ref.read(patientRepositoryProvider);

  @override
  Future<List<PatientMeasurement>> build(String patientId) async =>
      (await _repository.fetchMeasurements(patientId)).toList()
        ..sort(PatientMeasurement.compare);

  Future<PatientMeasurement> add(PatientMeasurement m) async {
    final created = await _repository.addMeasurement(m);
    _apply((current) => [...current, created]);
    return created;
  }

  Future<PatientMeasurement> edit(PatientMeasurement m) async {
    final saved = await _repository.updateMeasurement(m);
    _apply(
      (current) => [
        for (final x in current)
          if (x.id == saved.id) saved else x,
      ],
    );
    return saved;
  }

  /// Undo of [remove]: the same entry back, same id.
  Future<void> restore(PatientMeasurement m) async {
    final restored = await _repository.restoreMeasurement(m);
    _apply(
      (current) => [
        for (final x in current)
          if (x.id != restored.id) x,
        restored,
      ],
    );
  }

  Future<void> remove(String id) async {
    await _repository.deleteMeasurement(id);
    _apply(
      (current) => [
        for (final m in current)
          if (m.id != id) m,
      ],
    );
  }

  /// As [PatientListNotifier]: patch the loaded list, or fetch it again.
  void _apply(
    List<PatientMeasurement> Function(List<PatientMeasurement>) change,
  ) {
    final current = state.valueOrNull;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    state = AsyncData(change(current)..sort(PatientMeasurement.compare));
  }
}

/// The dietitian's own measurement fields, archived ones included, in
/// their order. The entry sheet offers the live ones; history shows all.
final measurementFieldsProvider =
    AsyncNotifierProvider<MeasurementFieldsNotifier, List<MeasurementField>>(
      MeasurementFieldsNotifier.new,
    );

class MeasurementFieldsNotifier extends AsyncNotifier<List<MeasurementField>> {
  PatientRepository get _repository => ref.read(patientRepositoryProvider);

  @override
  Future<List<MeasurementField>> build() =>
      _repository.fetchMeasurementFields();

  /// Adds [f] after the last field.
  Future<MeasurementField> add(MeasurementField f) async {
    final current = state.valueOrNull ?? const <MeasurementField>[];
    final next = current.fold<int>(
      -1,
      (a, x) => x.sortOrder > a ? x.sortOrder : a,
    );
    final created = await _repository.addMeasurementField(
      f.copyWith(sortOrder: next + 1),
    );
    _apply((list) => [...list, created]);
    return created;
  }

  Future<MeasurementField> save(MeasurementField f) async {
    final saved = await _repository.updateMeasurementField(f);
    _apply(
      (list) => [
        for (final x in list)
          if (x.id == saved.id) saved else x,
      ],
    );
    return saved;
  }

  /// Hides [f] from new entries; its past values stay.
  Future<void> archive(MeasurementField f) async {
    await save(f.copyWith(archived: true));
  }

  /// Offers an archived field again.
  Future<void> unarchive(MeasurementField f) async {
    await save(f.copyWith(archived: false));
  }

  void _apply(List<MeasurementField> Function(List<MeasurementField>) change) {
    final current = state.valueOrNull;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    state = AsyncData(change(current)..sort(MeasurementField.compare));
  }
}
