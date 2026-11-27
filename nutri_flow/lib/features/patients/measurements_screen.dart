import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/measurement_field.dart';
import 'package:nutri_flow/core/models/measurement_kind.dart';
import 'package:nutri_flow/core/models/patient_measurement.dart';
import 'package:nutri_flow/core/nutrition/body_metrics.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/features/patients/measurement_fields_sheet.dart';
import 'package:nutri_flow/features/patients/measurement_metrics.dart';
import 'package:nutri_flow/features/patients/measurement_sheet.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/charts/line.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// How the history is shown.
enum MeasurementsView { table, charts }

/// Pattern: Detail / History. One patient's measurements over the visits:
/// a table (newest first, one column per measurement ever taken, a tap
/// edits the visit) or a chart per measurement with its changes.
class MeasurementsScreen extends ConsumerStatefulWidget {
  const MeasurementsScreen({
    required this.patientId,
    super.key,
    this.initialView = MeasurementsView.table,
  });

  final String patientId;
  final MeasurementsView initialView;

  @override
  ConsumerState<MeasurementsScreen> createState() => _MeasurementsScreenState();
}

class _MeasurementsScreenState extends ConsumerState<MeasurementsScreen> {
  late MeasurementsView _view = widget.initialView;

  /// Visits the table shows, newest first; more on request.
  static const _page = 30;
  int _shown = _page;

  /// The record's height (the BMI's last resort). Read, not watched:
  /// also used from taps; build watches the list itself.
  double? get _recordHeight => ref
      .read(patientListProvider)
      .valueOrNull
      ?.where((p) => p.id == widget.patientId)
      .firstOrNull
      ?.heightCm;

  void _add() => unawaited(
    showMeasurementSheet(
      context,
      patientId: widget.patientId,
      recordHeightCm: _recordHeight,
    ),
  );

  void _edit(PatientMeasurement m) => unawaited(
    showMeasurementSheet(
      context,
      patientId: widget.patientId,
      existing: m,
      recordHeightCm: _recordHeight,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final visits = ref.watch(measurementsProvider(widget.patientId));
    // The fields only name custom columns: while they load or fail, the
    // typed values still show.
    final fields =
        ref.watch(measurementFieldsProvider).valueOrNull ??
        const <MeasurementField>[];
    final name = ref
        .watch(patientListProvider)
        .valueOrNull
        ?.where((p) => p.id == widget.patientId)
        .firstOrNull
        ?.fullName;
    final header = <Widget>[
      Semantics(
        header: true,
        child: _WholeWordTitle(l10n.patientsMeasurements),
      ),
      if (name != null) Text(name, style: t.body.copyWith(color: c.inkMuted)),
      const SizedBox(height: InkSpace.s4),
    ];
    final body = switch (visits) {
      AsyncData(:final value) when value.isEmpty => ListView(
        padding: _padding,
        children: [
          ...header,
          InkEmpty(
            line: l10n.patientsMeasurementsEmpty,
            actionLabel: l10n.measureAddVisit,
            onAction: _add,
          ),
        ],
      ),
      AsyncData(:final value) => _content(
        context,
        header,
        BodyMetrics.sorted(value),
        fields,
      ),
      AsyncError(:final error) => ListView(
        padding: _padding,
        children: [
          ...header,
          InkErrorInline(
            title: l10n.patientsMeasurementsLoadFailed,
            error: error,
            onRetry: () =>
                ref.invalidate(measurementsProvider(widget.patientId)),
          ),
        ],
      ),
      _ => ListView(
        padding: _padding,
        children: [
          ...header,
          const DelayedReveal(child: _HistorySkeleton()),
        ],
      ),
    };
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            InkTopBar(
              actions: [
                InkIconButton(
                  icon: InkIcons.sliders,
                  tooltip: l10n.measureManageFields,
                  onPressed: () =>
                      unawaited(showMeasurementFieldsSheet(context)),
                ),
                InkIconButton(
                  icon: InkIcons.plus,
                  tooltip: l10n.measureAddVisit,
                  onPressed: _add,
                ),
              ],
            ),
            Expanded(child: InkWidth(padded: false, child: body)),
          ],
        ),
      ),
    );
  }

  static const _padding = EdgeInsetsDirectional.fromSTEB(
    InkSpace.gutter,
    InkSpace.s2,
    InkSpace.gutter,
    InkSpace.s12,
  );

  Widget _content(
    BuildContext context,
    List<Widget> header,
    List<PatientMeasurement> ordered,
    List<MeasurementField> fields,
  ) {
    final l10n = AppLocalizations.of(context);
    final histories = historiesOf(
      ordered,
      fields,
      recordHeightCm: _recordHeight,
    );
    final switcher = InkSegmented<MeasurementsView>(
      semanticLabel: l10n.measureViewLabel,
      segments: [
        (MeasurementsView.table, l10n.measureViewTable),
        (MeasurementsView.charts, l10n.measureViewCharts),
      ],
      selected: _view,
      onChanged: (v) => setState(() => _view = v),
    );
    if (_view == MeasurementsView.charts) {
      final target = BodyMetrics.latest(ordered, MeasurementKind.targetWeight);
      return ListView.builder(
        padding: _padding,
        itemCount: header.length + 2 + histories.length,
        itemBuilder: (context, i) {
          if (i < header.length) return header[i];
          if (i == header.length) return switcher;
          if (i == header.length + 1) {
            return const SizedBox(height: InkSpace.s4);
          }
          final h = histories[i - header.length - 2];
          return Padding(
            padding: const EdgeInsetsDirectional.only(bottom: InkSpace.s3),
            child: MetricChart(
              key: ValueKey('chart-${h.metric.key}'),
              history: h,
              reference: switch (h.metric) {
                KindMetric(kind: MeasurementKind.weight) => target?.value,
                _ => null,
              },
            ),
          );
        },
      );
    }
    final newestFirst = ordered.reversed.toList();
    final shown = newestFirst.take(_shown).toList();
    final older = newestFirst.length - shown.length;
    return ListView(
      padding: _padding,
      children: [
        ...header,
        switcher,
        const SizedBox(height: InkSpace.s4),
        MeasurementTable(
          visits: shown,
          allVisits: ordered,
          histories: histories,
          fields: fields,
          recordHeightCm: _recordHeight,
          onTap: _edit,
        ),
        if (older > 0)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: InkSpace.s3),
            child: InkButton.secondary(
              label: l10n.measureShowOlder(older < _page ? older : _page),
              expand: true,
              onPressed: () => setState(() => _shown += _page),
            ),
          ),
      ],
    );
  }
}

/// One column of the table: a measurement, or blood pressure as one
/// "120/80" column.
sealed class _Column {
  const _Column();
}

final class _MetricColumn extends _Column {
  const _MetricColumn(this.metric);
  final Metric metric;
}

final class _PressureColumn extends _Column {
  const _PressureColumn();
}

final class _NotesColumn extends _Column {
  const _NotesColumn();
}

/// Visits as rows (in the order given), one column per measurement with
/// any value, units in the headers. Wider than the screen, it scrolls
/// sideways; a tap on a row opens that visit to edit.
class MeasurementTable extends StatelessWidget {
  const MeasurementTable({
    required this.visits,
    required this.allVisits,
    required this.histories,
    required this.fields,
    required this.onTap,
    super.key,
    this.recordHeightCm,
  });

  final List<PatientMeasurement> visits;

  /// Every visit, shown or not: a BMI uses the height of earlier ones.
  final List<PatientMeasurement> allVisits;

  /// Which measurements have values (over every visit, not only these).
  final List<MetricHistory> histories;
  final List<MeasurementField> fields;
  final double? recordHeightCm;
  final ValueChanged<PatientMeasurement> onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final scale = MediaQuery.textScalerOf(context);
    final columns = <_Column>[];
    for (final h in histories) {
      final m = h.metric;
      if (m case KindMetric(kind: MeasurementKind.systolic)) {
        columns.add(const _PressureColumn());
      } else if (m case KindMetric(kind: MeasurementKind.diastolic)) {
        if (!columns.contains(const _PressureColumn())) {
          columns.add(const _PressureColumn());
        }
      } else {
        columns.add(_MetricColumn(m));
      }
    }
    if (visits.any((v) => (v.notes ?? '').trim().isNotEmpty)) {
      columns.add(const _NotesColumn());
    }
    // BMI uses the height of earlier visits: worked out over every
    // visit, oldest first, then read per row.
    final all = BodyMetrics.sorted(allVisits);
    final bmi = BodyMetrics.bmiSeries(all, recordHeightCm: recordHeightCm);
    final bmiOf = {for (var i = 0; i < all.length; i++) all[i].id: bmi[i]};

    // A short date over its year: a long one at large text would fill a
    // phone's width and hide every value.
    final dateWidth = scale.scale(84);
    final valueWidth = scale.scale(96);
    final notesWidth = scale.scale(200);
    double widthOf(_Column col) => switch (col) {
      _NotesColumn() => notesWidth,
      _PressureColumn() => scale.scale(100),
      _MetricColumn() => valueWidth,
    };
    String headerOf(_Column col) => switch (col) {
      _MetricColumn(:final metric) => titleWithUnit(l10n, metric),
      _PressureColumn() => l10n.measureWithUnit(
        l10n.measureBloodPressure,
        l10n.unitMmHg,
      ),
      _NotesColumn() => l10n.labelNotes,
    };
    String cellOf(_Column col, PatientMeasurement v) {
      switch (col) {
        case _MetricColumn(:final metric):
          final value = _valueOf(metric, v, bmiOf);
          return value == null ? '' : metric.number(value);
        case _PressureColumn():
          final s = v.value(MeasurementKind.systolic);
          final d = v.value(MeasurementKind.diastolic);
          if (s == null || d == null) return '';
          return Format.ltr(
            l10n.measureBloodPressureValue(
              Format.num(s, places: 0),
              Format.num(d, places: 0),
            ),
          );
        case _NotesColumn():
          return (v.notes ?? '').trim();
      }
    }

    String spoken(PatientMeasurement v) => [
      for (final col in columns)
        if (cellOf(col, v) case final cell when cell.isNotEmpty)
          switch (col) {
            _MetricColumn(:final metric) => l10n.measureSpokenValue(
              metric.label(l10n),
              valueText(l10n, metric, _valueOf(metric, v, bmiOf)!),
            ),
            _PressureColumn() => l10n.measureSpokenValue(
              l10n.measureBloodPressure,
              l10n.measureValueWithUnit(cell, l10n.unitMmHg),
            ),
            _NotesColumn() => l10n.measureSpokenValue(l10n.labelNotes, cell),
          },
    ].join(', ');

    Widget cell(String text, double width, {TextStyle? style, int? lines}) =>
        SizedBox(
          width: width,
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: InkSpace.s2,
              vertical: InkSpace.s3,
            ),
            child: Text(
              text,
              style: style ?? t.body,
              maxLines: lines,
              overflow: lines == null ? null : TextOverflow.fade,
            ),
          ),
        );

    final headerRow = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        cell(
          l10n.measureColumnDate,
          dateWidth,
          style: t.captionStrong.copyWith(color: c.inkMuted),
        ),
        for (final col in columns)
          cell(
            headerOf(col),
            widthOf(col),
            style: t.captionStrong.copyWith(color: c.inkMuted),
          ),
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: InkSpace.cardRadius,
      ),
      child: ClipRRect(
        borderRadius: InkSpace.cardRadius,
        child: SingleChildScrollView(
          key: const ValueKey('measurement-table'),
          scrollDirection: Axis.horizontal,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(child: headerRow),
              for (final v in visits) ...[
                Divider(height: 1, thickness: 1, color: c.hairline),
                Semantics(
                  button: true,
                  label: l10n.measureRowSemantics(
                    l10n.dayMonthYear(v.measuredOn),
                    spoken(v),
                  ),
                  excludeSemantics: true,
                  child: InkWell(
                    key: ValueKey('measurement-row-${v.id}'),
                    onTap: () => onTap(v),
                    child: Row(
                      children: [
                        SizedBox(
                          width: dateWidth,
                          child: Padding(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: InkSpace.s2,
                              vertical: InkSpace.s3,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.dayShortMonth(v.measuredOn),
                                  style: t.bodyStrong,
                                ),
                                Text(
                                  '${v.measuredOn.year}',
                                  style: t.caption.copyWith(color: c.inkMuted),
                                ),
                              ],
                            ),
                          ),
                        ),
                        for (final col in columns)
                          cell(
                            cellOf(col, v),
                            widthOf(col),
                            lines: col is _NotesColumn ? 2 : null,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static double? _valueOf(
    Metric metric,
    PatientMeasurement v,
    Map<String, double?> bmiOf,
  ) => switch (metric) {
    BmiMetric() => bmiOf[v.id],
    _ => metric.series([v]).single,
  };
}

/// One measurement over the visits: its latest value and changes, a line
/// spaced by date (the target as a dashed level on the weight chart), and
/// the first and last dates under it.
class MetricChart extends StatelessWidget {
  const MetricChart({required this.history, super.key, this.reference});

  final MetricHistory history;
  final double? reference;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final points = history.points;
    final first = points.first;
    final last = points.last;
    final metric = history.metric;
    // The year only when the line spans more than one.
    String dateOf(DateTime d) => first.on.year == last.on.year
        ? l10n.dayShortMonth(d)
        : l10n.dayShortMonthYear(d);
    // Days since the first visit: the x of each point.
    double dayOf(DateTime d) => DateTime.utc(d.year, d.month, d.day)
        .difference(DateTime.utc(first.on.year, first.on.month, first.on.day))
        .inDays
        .toDouble();
    return InkTile.card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(titleWithUnit(l10n, metric), style: t.bodyStrong),
          ),
          const SizedBox(height: InkSpace.s1),
          Wrap(
            spacing: InkSpace.s1,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Text(
                metric.number(last.value),
                textDirection: TextDirection.ltr,
                style: t.title,
              ),
              if (metric.unit(l10n) case final unit?)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    bottom: InkSpace.s1,
                  ),
                  child: Text(
                    unit,
                    style: t.caption.copyWith(color: c.inkMuted),
                  ),
                ),
            ],
          ),
          Text(
            l10n.measureLatestVisit(l10n.dayMonthYear(last.on)),
            style: t.caption.copyWith(color: c.inkMuted),
          ),
          for (final line in changeLines(l10n, history))
            Text(line, style: t.captionStrong.copyWith(color: c.inkMuted)),
          const SizedBox(height: InkSpace.s3),
          TrendLine(
            followDirection: true,
            height: 104,
            scene: LineScene(
              values: [for (final p in points) p.value],
              xs: [for (final p in points) dayOf(p.on)],
              reference: reference,
              referenceColor: c.inkMuted,
              line: c.progress,
              fill: c.progress.withValues(alpha: 0.18),
              dot: c.progress,
              grid: c.hairline,
            ),
            semanticLabel: l10n.measureChartSemantics(
              points.length,
              metric.label(l10n),
              valueText(l10n, metric, first.value),
              valueText(l10n, metric, last.value),
            ),
          ),
          const SizedBox(height: InkSpace.s1),
          // Outside the painter, in a row that mirrors with the chart:
          // the first visit at the start, the latest at the end.
          // Short months, each end as wide as it needs: at large text a
          // long month in half the card would break inside the word.
          ExcludeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(
                  child: Text(
                    dateOf(first.on),
                    style: t.caption.copyWith(color: c.inkMuted),
                  ),
                ),
                if (points.length > 1) ...[
                  const SizedBox(width: InkSpace.s2),
                  Flexible(
                    child: Text(
                      dateOf(last.on),
                      textAlign: TextAlign.end,
                      style: t.caption.copyWith(color: c.inkMuted),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (reference != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: InkSpace.s1),
              child: Text(
                l10n.measureChartTarget(valueText(l10n, metric, reference!)),
                style: t.caption.copyWith(color: c.inkMuted),
              ),
            ),
        ],
      ),
    );
  }
}

/// The screen's title in the title size, or a step down (section, then
/// body) when its longest word would not fit the width at the reader's
/// text size: a title broken inside a word ("Measure / ments") is hard to
/// read. The text still scales with the reader's setting.
class _WholeWordTitle extends StatelessWidget {
  const _WholeWordTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final direction = Directionality.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final locale = Localizations.maybeLocaleOf(context);
    final longest = text
        .split(RegExp(r'\s+'))
        .fold('', (a, b) => b.length > a.length ? b : a);
    return LayoutBuilder(
      builder: (context, box) {
        bool fits(TextStyle style) {
          final painter = TextPainter(
            text: TextSpan(text: longest, style: style),
            textDirection: direction,
            textScaler: scaler,
            locale: locale,
            maxLines: 1,
          )..layout();
          final width = painter.width;
          painter.dispose();
          return width <= box.maxWidth;
        }

        final style = [
          t.title,
          t.section,
        ].firstWhere(fits, orElse: () => t.bodyStrong);
        return Text(text, style: style);
      },
    );
  }
}

/// While the history loads: the switcher and a table's first rows.
class _HistorySkeleton extends StatelessWidget {
  const _HistorySkeleton();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Skeleton(height: 44, radius: InkSpace.cardRadius),
      SizedBox(height: InkSpace.s4),
      Skeleton(height: 240, radius: InkSpace.cardRadius),
    ],
  );
}
