/// Values worked out from a patient's measurements, never stored: BMI,
/// the waist-to-hip ratio, the latest value of a measurement and how it
/// changed. The PDF works them out the same way
/// (`NutriFlow-backend/app/body_metrics.py`); both are held to the shared
/// cases in `NutriFlow-backend/tests/data/body_metrics_vectors.json`.
library;

import 'package:nutri_flow/core/models/measurement_kind.dart';
import 'package:nutri_flow/core/models/patient_measurement.dart';
import 'package:nutri_flow/core/nutrition/nutrition_math.dart';

/// A value and the day it was measured.
typedef DatedValue = ({DateTime on, double value});

/// A measurement's latest value with the change since the visit before
/// it and since the first visit. Visits without the value are skipped, so
/// "previous" is the previous visit that measured it.
class MetricChange {
  const MetricChange({required this.latest, this.previous, this.first});

  final DatedValue latest;

  /// Null when only one visit measured it.
  final DatedValue? previous;
  final DatedValue? first;

  double? get sincePrevious =>
      previous == null ? null : latest.value - previous!.value;
  double? get sinceFirst => first == null ? null : latest.value - first!.value;
}

abstract final class BodyMetrics {
  /// kg / m², or null without both values.
  static double? bmi({double? weightKg, double? heightCm}) {
    if (weightKg == null || heightCm == null) return null;
    if (weightKg <= 0 || heightCm <= 0) return null;
    return NutritionMath.bmi(weightKg: weightKg, heightCm: heightCm);
  }

  /// Waist / hip, or null without both values.
  static double? waistToHip({double? waistCm, double? hipCm}) {
    if (waistCm == null || hipCm == null) return null;
    if (waistCm <= 0 || hipCm <= 0) return null;
    return waistCm / hipCm;
  }

  /// [visits] oldest first ([PatientMeasurement.compare]).
  static List<PatientMeasurement> sorted(Iterable<PatientMeasurement> visits) =>
      [...visits]..sort(PatientMeasurement.compare);

  /// The height each visit's BMI uses, visit by visit (oldest first): the
  /// visit's own height, else the latest height measured before it, else
  /// the patient record's [recordHeightCm].
  static List<double?> bmiHeights(
    Iterable<PatientMeasurement> visits, {
    double? recordHeightCm,
  }) {
    double? known;
    return [
      for (final v in sorted(visits))
        if (v.heightCm case final h?) known = h else known ?? recordHeightCm,
    ];
  }

  /// Each visit's BMI (oldest first); null where the visit has no weight
  /// or no height can be found.
  static List<double?> bmiSeries(
    Iterable<PatientMeasurement> visits, {
    double? recordHeightCm,
  }) {
    final ordered = sorted(visits);
    final heights = bmiHeights(ordered, recordHeightCm: recordHeightCm);
    return [
      for (var i = 0; i < ordered.length; i++)
        bmi(weightKg: ordered[i].weightKg, heightCm: heights[i]),
    ];
  }

  /// Each visit's waist-to-hip ratio (oldest first).
  static List<double?> waistToHipSeries(Iterable<PatientMeasurement> visits) =>
      [
        for (final v in sorted(visits))
          waistToHip(waistCm: v.waistCm, hipCm: v.hipCm),
      ];

  /// [kind]'s value at each visit (oldest first).
  static List<double?> series(
    Iterable<PatientMeasurement> visits,
    MeasurementKind kind,
  ) => [for (final v in sorted(visits)) v.value(kind)];

  /// A custom field's value at each visit (oldest first).
  static List<double?> customSeries(
    Iterable<PatientMeasurement> visits,
    String fieldId,
  ) => [for (final v in sorted(visits)) v.customValues[fieldId]];

  /// The latest value of [values] (one per visit in [dates], oldest
  /// first) with its changes; null when no visit has one.
  static MetricChange? change(List<DateTime> dates, List<double?> values) {
    final dated = [
      for (var i = 0; i < values.length && i < dates.length; i++)
        if (values[i] case final v?) (on: dates[i], value: v),
    ];
    if (dated.isEmpty) return null;
    return MetricChange(
      latest: dated.last,
      previous: dated.length > 1 ? dated[dated.length - 2] : null,
      first: dated.length > 1 ? dated.first : null,
    );
  }

  /// [kind]'s latest measured value, with its day; null when never
  /// measured.
  static DatedValue? latest(
    Iterable<PatientMeasurement> visits,
    MeasurementKind kind,
  ) {
    final ordered = sorted(visits);
    for (final v in ordered.reversed) {
      if (v.value(kind) case final x?) return (on: v.measuredOn, value: x);
    }
    return null;
  }
}
