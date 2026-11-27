import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/measurement_kind.dart';

/// The app's catalog of measurements refuses exactly what the database
/// refuses: every range equals its check
/// (`patient_measurements_<column>_range`) and every value's decimals
/// equal its column's scale, as the migrations (applied in order) leave
/// them.
void main() {
  final files =
      Directory('../supabase/migrations')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.sql'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  final ranges = <String, (double, double)>{};
  final scales = <String, int>{};
  for (final f in files) {
    final sql = f.readAsStringSync();
    if (!sql.contains('patient_measurements')) continue;
    // A named check written out: patient_measurements_x_range check
    // (x between 1 and 2).
    for (final m in RegExp(
      r'patient_measurements_(\w+?)_range\s+check\s*\(\s*\w+\s+between\s+'
      r'([\d.]+)\s+and\s+([\d.]+)',
    ).allMatches(sql)) {
      ranges[m[1]!] = (double.parse(m[2]!), double.parse(m[3]!));
    }
    // The table of ranges a loop turns into those checks.
    if (sql.contains("'patient_measurements_' || r.col || '_range'")) {
      for (final m in RegExp(
        r"\('(\w+)',\s*'([\d.]+)',\s*'([\d.]+)'\)",
      ).allMatches(sql)) {
        ranges[m[1]!] = (double.parse(m[2]!), double.parse(m[3]!));
      }
    }
    for (final m in RegExp(
      r'\b(\w+)\s+numeric\(\s*\d+\s*,\s*(\d+)\s*\)',
    ).allMatches(sql)) {
      scales[m[1]!] = int.parse(m[2]!);
    }
    for (final m in RegExp(r'\b(\w+)\s+smallint\b').allMatches(sql)) {
      scales[m[1]!] = 0;
    }
  }

  test('the migrations hold a range for every measurement', () {
    expect(
      ranges.keys,
      containsAll([for (final k in MeasurementKind.values) k.column]),
    );
  });

  for (final k in MeasurementKind.values) {
    test('${k.column}: range and decimals as the database', () {
      expect(ranges[k.column], (k.min, k.max), reason: 'range');
      expect(scales[k.column], k.decimals, reason: 'decimals');
    });
  }

  test('columns are unique and found by name', () {
    final columns = [for (final k in MeasurementKind.values) k.column];
    expect(columns.toSet(), hasLength(columns.length));
    for (final k in MeasurementKind.values) {
      expect(MeasurementKind.byColumn(k.column), k);
    }
    expect(MeasurementKind.byColumn('bmi'), isNull);
  });

  test('every group has measurements, in catalog order', () {
    for (final g in MeasurementGroup.values) {
      expect(MeasurementKind.of(g), isNotEmpty);
    }
    expect(MeasurementKind.of(MeasurementGroup.basic), [
      MeasurementKind.weight,
      MeasurementKind.height,
      MeasurementKind.targetWeight,
    ]);
  });
}
