import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/measurement_field.dart';
import 'package:nutri_flow/core/models/measurement_kind.dart';
import 'package:nutri_flow/core/models/patient_measurement.dart';

void main() {
  final row = <String, dynamic>{
    'id': 'm1',
    'patient_id': 'p1',
    'measured_on': '2026-11-20',
    'created_at': '2026-11-20T09:30:00Z',
    'weight_kg': 81,
    'hip_cm': 100.5,
    'systolic_mmhg': 120,
    'diastolic_mmhg': 80,
    'neck_cm': null,
    'custom_values': {'f1': 22.5, 'f2': 'not a number'},
    'notes': 'ok',
  };

  test('reads every typed column and the custom values', () {
    final m = PatientMeasurement.fromMap(row);
    expect(m.values, {
      MeasurementKind.weight: 81,
      MeasurementKind.hip: 100.5,
      MeasurementKind.systolic: 120,
      MeasurementKind.diastolic: 80,
    });
    expect(m.customValues, {'f1': 22.5});
    expect(m.createdAt, DateTime.utc(2026, 11, 20, 9, 30));
    expect(m.hasValue, isTrue);
  });

  test('a row from before item 7 (three columns, no custom values) reads', () {
    final m = PatientMeasurement.fromMap({
      'id': 'm0',
      'patient_id': 'p1',
      'measured_on': '2026-01-05',
      'weight_kg': 80,
      'waist_cm': 90,
      'body_fat_pct': null,
    });
    expect(m.weightKg, 80);
    expect(m.waistCm, 90);
    expect(m.customValues, isEmpty);
  });

  test('notes alone are not a measurement', () {
    final m = PatientMeasurement(
      id: '',
      patientId: 'p1',
      measuredOn: DateTime(2026, 11, 20),
      notes: 'just a chat',
    );
    expect(m.hasValue, isFalse);
  });

  test('a new entry sends only what was measured', () {
    final m = PatientMeasurement.fromMap(row);
    final insert = m.toInsertMap();
    expect(insert, {
      'patient_id': 'p1',
      'measured_on': '2026-11-20',
      'weight_kg': 81.0,
      'hip_cm': 100.5,
      'systolic_mmhg': 120.0,
      'diastolic_mmhg': 80.0,
      'custom_values': {'f1': 22.5},
      'notes': 'ok',
    });
    expect(
      m
          .copyWith(customValues: const {})
          .toInsertMap()
          .containsKey('custom_values'),
      isFalse,
    );
  });

  test('an edit sends every column, so a cleared value is cleared', () {
    final m = PatientMeasurement.fromMap(row).copyWith(
      values: const {MeasurementKind.weight: 80.5},
      customValues: const {},
      clearNotes: true,
    );
    final update = m.toUpdateMap();
    for (final k in MeasurementKind.values) {
      expect(update.containsKey(k.column), isTrue, reason: k.column);
    }
    expect(update['weight_kg'], 80.5);
    expect(update['hip_cm'], isNull);
    expect(update['custom_values'], isEmpty);
    expect(update['notes'], isNull);
    expect(update.containsKey('patient_id'), isFalse);
    expect(update.containsKey('id'), isFalse);
  });

  test('Undo of a delete puts back the same row: same id and write time', () {
    final m = PatientMeasurement.fromMap(row);
    final restore = m.toRestoreMap();
    expect(restore['id'], 'm1');
    expect(restore['created_at'], '2026-11-20T09:30:00.000Z');
    expect(restore['weight_kg'], 81.0);
  });

  test('oldest first: by day, then by write time (none first), then id', () {
    PatientMeasurement at(String id, String day, [String? created]) =>
        PatientMeasurement.fromMap({
          'id': id,
          'patient_id': 'p',
          'measured_on': day,
          'created_at': created,
          'weight_kg': 70,
        });
    final list = [
      at('c', '2026-01-02', '2026-01-02T10:00:00Z'),
      at('b', '2026-01-02', '2026-01-02T09:00:00Z'),
      at('z', '2026-01-02'),
      at('a', '2026-01-01', '2026-01-01T09:00:00Z'),
    ]..sort(PatientMeasurement.compare);
    expect([for (final m in list) m.id], ['a', 'z', 'b', 'c']);
  });

  test('a field is sent trimmed, without an owner (the caller)', () {
    const f = MeasurementField(
      id: 'f1',
      label: '  Grip ',
      unit: ' kg ',
      minValue: 5,
      maxValue: 80,
    );
    expect(f.toInsertMap(), {
      'label': 'Grip',
      'unit': 'kg',
      'decimals': 1,
      'min_value': 5.0,
      'max_value': 80.0,
      'sort_order': 0,
      'archived': false,
    });
    expect(f.labelKey, 'grip');
    final read = MeasurementField.fromMap({
      'id': 'f1',
      'label': 'Grip',
      'unit': 'kg',
      'decimals': 2,
      'min_value': null,
      'max_value': 9.5,
      'sort_order': 3,
      'archived': true,
    });
    expect(read.decimals, 2);
    expect(read.minValue, isNull);
    expect(read.maxValue, 9.5);
    expect(read.archived, isTrue);
  });
}
