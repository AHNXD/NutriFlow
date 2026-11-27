import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/measurement_kind.dart';
import 'package:nutri_flow/core/models/patient_measurement.dart';
import 'package:nutri_flow/core/nutrition/body_metrics.dart';
import 'package:nutri_flow/core/nutrition/nutrition_math.dart';
import 'package:nutri_flow/core/text/format.dart';

/// The app and the PDF (NutriFlow-backend/app/body_metrics.py) work the
/// calculated measurements out the same way: both are held to the same
/// vectors, read here from the backend's tests.
void main() {
  final vectors =
      jsonDecode(
            File(
              '../NutriFlow-backend/tests/data/body_metrics_vectors.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;

  void near(double? actual, Object? expected, String what) {
    if (expected == null) {
      expect(actual, isNull, reason: what);
      return;
    }
    expect(actual, closeTo((expected as num).toDouble(), 1e-9), reason: what);
  }

  DateTime? day(Object? s) => s == null ? null : DateTime.parse(s as String);

  test('BMI', () {
    for (final v in vectors['bmi'] as List<dynamic>) {
      final m = v as Map<String, dynamic>;
      near(
        BodyMetrics.bmi(
          weightKg: (m['weight_kg'] as num?)?.toDouble(),
          heightCm: (m['height_cm'] as num?)?.toDouble(),
        ),
        m['bmi'],
        '$m',
      );
    }
  });

  test('BMI bands', () {
    for (final v in vectors['bmi_bands'] as List<dynamic>) {
      final m = v as Map<String, dynamic>;
      expect(
        NutritionMath.bmiBand((m['bmi'] as num).toDouble()).name,
        m['band'],
        reason: '$m',
      );
    }
  });

  test('values round as the PDF rounds them (a tie away from zero)', () {
    for (final v in vectors['fixed'] as List<dynamic>) {
      final m = v as Map<String, dynamic>;
      final value = (m['value'] as num).toDouble();
      final places = m['places'] as int;
      final text = m['text'] as String;
      expect(value.toStringAsFixed(places), text, reason: '$m');
      // The app then drops the trailing zeros.
      var trimmed = text.contains('.')
          ? text.replaceFirst(RegExp(r'0+$'), '')
          : text;
      if (trimmed.endsWith('.')) {
        trimmed = trimmed.substring(0, trimmed.length - 1);
      }
      expect(Format.num(value, places: places), trimmed, reason: '$m');
    }
  });

  test('waist-to-hip ratio', () {
    for (final v in vectors['whr'] as List<dynamic>) {
      final m = v as Map<String, dynamic>;
      near(
        BodyMetrics.waistToHip(
          waistCm: (m['waist_cm'] as num?)?.toDouble(),
          hipCm: (m['hip_cm'] as num?)?.toDouble(),
        ),
        m['whr'],
        '$m',
      );
    }
  });

  for (final h in vectors['histories'] as List<dynamic>) {
    final history = h as Map<String, dynamic>;
    test('history: ${history['name']}', () {
      final visits = [
        for (final v in history['visits'] as List<dynamic>)
          PatientMeasurement.fromMap({
            'patient_id': 'p',
            ...v as Map<String, dynamic>,
          }),
      ];
      final record = (history['patient_height_cm'] as num?)?.toDouble();
      final expected = history['expected'] as Map<String, dynamic>;
      final ordered = BodyMetrics.sorted(visits);
      expect([for (final v in ordered) v.id], expected['order']);

      final bmi = BodyMetrics.bmiSeries(visits, recordHeightCm: record);
      final whr = BodyMetrics.waistToHipSeries(visits);
      for (var i = 0; i < ordered.length; i++) {
        near(bmi[i], (expected['bmi'] as List<dynamic>)[i], 'bmi $i');
        near(whr[i], (expected['whr'] as List<dynamic>)[i], 'whr $i');
      }

      List<double?> seriesOf(String key) {
        if (key == 'bmi') return bmi;
        if (key == 'whr') return whr;
        if (key.startsWith('custom:')) {
          return BodyMetrics.customSeries(visits, key.substring(7));
        }
        final kind = MeasurementKind.byColumn(key);
        expect(kind, isNotNull, reason: 'no measurement for $key');
        return BodyMetrics.series(visits, kind!);
      }

      final dates = [for (final v in ordered) v.measuredOn];
      final changes = expected['changes'] as Map<String, dynamic>;
      for (final MapEntry(:key, :value) in changes.entries) {
        final change = BodyMetrics.change(dates, seriesOf(key));
        if (value == null) {
          expect(change, isNull, reason: key);
          continue;
        }
        final e = value as Map<String, dynamic>;
        expect(change, isNotNull, reason: key);
        near(change!.latest.value, e['latest'], '$key latest');
        expect(change.latest.on, day(e['latest_on']), reason: key);
        near(change.previous?.value, e['previous'], '$key previous');
        expect(change.previous?.on, day(e['previous_on']), reason: key);
        near(change.first?.value, e['first'], '$key first');
        expect(change.first?.on, day(e['first_on']), reason: key);
        near(change.sincePrevious, e['since_previous'], '$key since prev');
        near(change.sinceFirst, e['since_first'], '$key since first');
      }

      final latest = expected['latest'] as Map<String, dynamic>? ?? {};
      for (final MapEntry(:key, :value) in latest.entries) {
        final got = BodyMetrics.latest(visits, MeasurementKind.byColumn(key)!);
        if (value == null) {
          expect(got, isNull, reason: key);
          continue;
        }
        final e = value as Map<String, dynamic>;
        near(got?.value, e['value'], '$key latest');
        expect(got?.on, day(e['on']), reason: key);
      }
    });
  }
}
