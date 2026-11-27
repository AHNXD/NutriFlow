import 'package:flutter/material.dart';
import 'package:nutri_flow/core/models/measurement_field.dart';
import 'package:nutri_flow/core/models/measurement_kind.dart';
import 'package:nutri_flow/core/models/patient_measurement.dart';
import 'package:nutri_flow/core/nutrition/body_metrics.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';

/// One measurement as the history shows it: a typed one, a calculated one
/// (BMI, waist-to-hip ratio) or one of the dietitian's own fields.
sealed class Metric {
  const Metric();

  /// Stable across rebuilds: keys widgets and columns.
  String get key;
  String label(AppLocalizations l10n);

  /// Null for a plain number (a level, a ratio, a field without a unit).
  String? unit(AppLocalizations l10n);
  int get decimals;

  /// The value at each of [ordered] (oldest first, see
  /// [BodyMetrics.sorted]); null where the visit has none.
  List<double?> series(
    List<PatientMeasurement> ordered, {
    double? recordHeightCm,
  });

  String number(double v) => Format.num(v, places: decimals);
}

final class KindMetric extends Metric {
  const KindMetric(this.kind);
  final MeasurementKind kind;

  @override
  String get key => kind.column;
  @override
  String label(AppLocalizations l10n) => kind.label(l10n);
  @override
  String? unit(AppLocalizations l10n) => kind.unitLabel(l10n);
  @override
  int get decimals => kind.decimals;
  @override
  List<double?> series(
    List<PatientMeasurement> ordered, {
    double? recordHeightCm,
  }) => BodyMetrics.series(ordered, kind);
}

final class BmiMetric extends Metric {
  const BmiMetric();
  @override
  String get key => 'bmi';
  @override
  String label(AppLocalizations l10n) => l10n.measureBmi;
  @override
  String? unit(AppLocalizations l10n) => l10n.unitBmi;
  @override
  int get decimals => 1;
  @override
  List<double?> series(
    List<PatientMeasurement> ordered, {
    double? recordHeightCm,
  }) => BodyMetrics.bmiSeries(ordered, recordHeightCm: recordHeightCm);
}

final class WhrMetric extends Metric {
  const WhrMetric();
  @override
  String get key => 'whr';
  @override
  String label(AppLocalizations l10n) => l10n.measureWhr;
  @override
  String? unit(AppLocalizations l10n) => null;
  @override
  int get decimals => 2;
  @override
  List<double?> series(
    List<PatientMeasurement> ordered, {
    double? recordHeightCm,
  }) => BodyMetrics.waistToHipSeries(ordered);
}

final class CustomMetric extends Metric {
  const CustomMetric(this.field);
  final MeasurementField field;

  @override
  String get key => 'custom:${field.id}';

  /// An archived field keeps its name in the history, marked as such.
  @override
  String label(AppLocalizations l10n) =>
      field.archived ? l10n.measureArchivedLabel(field.label) : field.label;
  @override
  String? unit(AppLocalizations l10n) =>
      field.unit.trim().isEmpty ? null : field.unit.trim();
  @override
  int get decimals => field.decimals;
  @override
  List<double?> series(
    List<PatientMeasurement> ordered, {
    double? recordHeightCm,
  }) => BodyMetrics.customSeries(ordered, field.id);
}

/// Every measurement in the order the app shows them: each group's typed
/// values with the calculated ones beside what they come from, then the
/// dietitian's fields (archived ones too: history keeps them).
List<Metric> allMetrics(List<MeasurementField> fields) => [
  for (final k in MeasurementKind.values) ...[
    KindMetric(k),
    if (k == MeasurementKind.weight) const BmiMetric(),
    if (k == MeasurementKind.hip) const WhrMetric(),
  ],
  for (final f in [...fields]..sort(MeasurementField.compare)) CustomMetric(f),
];

/// One measurement's values over the visits, with its latest value and
/// changes; [change] is null when no visit has it.
class MetricHistory {
  MetricHistory._(this.metric, this.dates, this.values, this.change);

  factory MetricHistory.of(
    Metric metric,
    List<PatientMeasurement> ordered, {
    double? recordHeightCm,
  }) {
    final values = metric.series(ordered, recordHeightCm: recordHeightCm);
    final dates = [for (final v in ordered) v.measuredOn];
    return MetricHistory._(
      metric,
      dates,
      values,
      BodyMetrics.change(dates, values),
    );
  }

  final Metric metric;
  final List<DateTime> dates;
  final List<double?> values;
  final MetricChange? change;

  bool get hasAny => change != null;

  /// The visits that have a value: (day, value), oldest first.
  List<DatedValue> get points => [
    for (var i = 0; i < values.length; i++)
      if (values[i] case final v?) (on: dates[i], value: v),
  ];
}

/// Every metric of [fields] that some visit has, with its history.
List<MetricHistory> historiesOf(
  List<PatientMeasurement> visits,
  List<MeasurementField> fields, {
  double? recordHeightCm,
}) {
  final ordered = BodyMetrics.sorted(visits);
  return [
    for (final m in allMetrics(fields))
      if (MetricHistory.of(m, ordered, recordHeightCm: recordHeightCm)
          case final h when h.hasAny)
        h,
  ];
}

/// "81 kg", the number kept left to right inside Arabic.
String valueText(AppLocalizations l10n, Metric metric, double v) {
  final unit = metric.unit(l10n);
  final n = Format.ltr(metric.number(v));
  return unit == null ? n : l10n.measureValueWithUnit(n, unit);
}

/// "+0.8 kg", "−3 kg" or "0 kg".
String changeText(AppLocalizations l10n, Metric metric, double delta) {
  final unit = metric.unit(l10n);
  final n = Format.signed(delta, places: metric.decimals);
  return unit == null ? n : l10n.measureValueWithUnit(n, unit);
}

/// The column header and chart title: "Weight (kg)".
String titleWithUnit(AppLocalizations l10n, Metric metric) {
  final unit = metric.unit(l10n);
  return unit == null
      ? metric.label(l10n)
      : l10n.measureWithUnit(metric.label(l10n), unit);
}

/// The two change lines under a latest value: since the visit before and
/// since the first visit. Empty with a single visit.
List<String> changeLines(AppLocalizations l10n, MetricHistory h) {
  final c = h.change;
  if (c == null) return const [];
  return [
    if (c.sincePrevious case final d?)
      l10n.measureSincePrevious(changeText(l10n, h.metric, d)),
    if ((c.sinceFirst, c.first) case (final d?, final first?))
      l10n.measureSinceFirst(
        changeText(l10n, h.metric, d),
        l10n.dayMonth(first.on),
      ),
  ];
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// A small read-out of one latest value with its changes, for the
/// profile's summary and the charts' headers.
class MetricReadout extends StatelessWidget {
  const MetricReadout({
    required this.history,
    super.key,
    this.extra,
    this.latestVisit,
  });

  final MetricHistory history;

  /// A line under the value (the BMI band, say).
  final String? extra;

  /// The day of the latest visit the read-out sits under: a value measured
  /// on another day says its own date.
  final DateTime? latestVisit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final latest = history.change!.latest;
    final unit = history.metric.unit(l10n);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          history.metric.label(l10n),
          style: t.captionStrong.copyWith(color: c.inkMuted),
        ),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: InkSpace.s1,
          children: [
            Text(
              history.metric.number(latest.value),
              textDirection: TextDirection.ltr,
              style: t.title,
            ),
            if (unit != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: InkSpace.s1),
                child: Text(unit, style: t.caption.copyWith(color: c.inkMuted)),
              ),
          ],
        ),
        if (extra != null) Text(extra!, style: t.captionStrong),
        if (latestVisit case final visit? when !_sameDay(visit, latest.on))
          Text(
            l10n.measureMeasuredOn(l10n.dayMonthYear(latest.on)),
            style: t.caption.copyWith(color: c.inkMuted),
          ),
        for (final line in changeLines(l10n, history))
          Text(line, style: t.caption.copyWith(color: c.inkMuted)),
      ],
    );
  }
}
