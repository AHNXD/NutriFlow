import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/measurement_field.dart';
import 'package:nutri_flow/core/models/measurement_kind.dart';
import 'package:nutri_flow/core/models/patient_measurement.dart';
import 'package:nutri_flow/core/nutrition/body_metrics.dart';
import 'package:nutri_flow/core/nutrition/nutrition_math.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/core/text/number_input.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/data/providers/session_gate_observer.dart';
import 'package:nutri_flow/data/repositories/patient_repository.dart';
import 'package:nutri_flow/features/patients/measurement_fields_sheet.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';

/// Records a visit's measurements, or edits [existing]: every value
/// optional, each in its unit, BMI and the waist-to-hip ratio worked out
/// as they are typed. Returns the saved entry, or null when closed
/// (nothing saved) or when [existing] was deleted from the sheet.
///
/// [recordHeightCm] (the patient record's height) is the BMI's last
/// resort when no visit up to this one measured the height.
Future<PatientMeasurement?> showMeasurementSheet(
  BuildContext context, {
  required String patientId,
  PatientMeasurement? existing,
  double? recordHeightCm,
}) => showInkSheet<PatientMeasurement>(
  context,
  fullHeight: true,
  builder: (_) => MeasurementSheet(
    patientId: patientId,
    existing: existing,
    recordHeightCm: recordHeightCm,
  ),
);

/// The validation message for [text] typed into a value with [decimals]
/// places and the inclusive range [min]..[max] (either may be open), or
/// null when it is empty or acceptable. Pure: the sheet and its tests
/// share it.
String? measurementError(
  AppLocalizations l10n,
  String text, {
  required int decimals,
  double? min,
  double? max,
  String? unit,
}) {
  switch (NumberInput.parse(text, decimals: decimals)) {
    case NumberEmpty():
      return null;
    case NumberInvalid():
      return decimals == 0
          ? l10n.measureWholeNumber
          : l10n.measureInvalidNumber;
    case NumberTooPrecise(:final decimals):
      return decimals == 0
          ? l10n.measureWholeNumber
          : l10n.measureTooManyDecimals(decimals);
    case NumberValue(:final value):
      // The database's own bound for a number in custom_values.
      if (value.abs() > 1e9) return l10n.measureInvalidNumber;
      final outside =
          (min != null && value < min) || (max != null && value > max);
      if (!outside) return null;
      final lo = min == null ? null : Format.num(min, places: 2);
      final hi = max == null ? null : Format.num(max, places: 2);
      if (lo != null && hi != null) {
        return unit == null
            ? l10n.measureRangeNoUnit(lo, hi)
            : l10n.measureRange(lo, hi, unit);
      }
      if (lo != null) {
        return l10n.measureAtLeast(
          unit == null ? lo : l10n.measureValueWithUnit(lo, unit),
        );
      }
      return l10n.measureAtMost(
        unit == null ? hi! : l10n.measureValueWithUnit(hi!, unit),
      );
  }
}

/// The blood pressure rule, or null when kept: both values or neither,
/// systolic above diastolic.
String? bloodPressureError(
  AppLocalizations l10n, {
  required String systolic,
  required String diastolic,
}) {
  final s = NumberInput.parse(systolic, decimals: 0);
  final d = NumberInput.parse(diastolic, decimals: 0);
  if (s is NumberEmpty && d is NumberEmpty) return null;
  if (s is NumberEmpty || d is NumberEmpty) return l10n.measureBpBoth;
  if (s case NumberValue(value: final sv)) {
    if (d case NumberValue(value: final dv) when sv <= dv) {
      return l10n.measureBpOrder;
    }
  }
  return null;
}

/// The longest notes an entry keeps (patient_measurements' notes check).
const maxNotes = 2000;

class MeasurementSheet extends ConsumerStatefulWidget {
  const MeasurementSheet({
    required this.patientId,
    super.key,
    this.existing,
    this.recordHeightCm,
  });

  final String patientId;
  final PatientMeasurement? existing;
  final double? recordHeightCm;

  @override
  ConsumerState<MeasurementSheet> createState() => _MeasurementSheetState();
}

class _MeasurementSheetState extends ConsumerState<MeasurementSheet> {
  final _form = GlobalKey<FormState>();
  late DateTime _on = widget.existing?.measuredOn ?? _today();
  late final Map<MeasurementKind, TextEditingController> _typed = {
    for (final k in MeasurementKind.values)
      k: TextEditingController(text: _initial(widget.existing?.value(k), k))
        ..addListener(_changed),
  };

  /// One per custom field shown, made the first time it shows.
  final Map<String, TextEditingController> _custom = {};

  /// Archived fields whose stored value is to be removed on save (an
  /// archived field's value can be kept or removed, never changed).
  final Set<String> _removedArchived = {};
  late final _notes = TextEditingController(text: widget.existing?.notes ?? '')
    ..addListener(_changed);

  /// Bumped on every keystroke: only what reads all the values (the
  /// calculated ones, Save) listens, so typing rebuilds one field.
  final _tick = ValueNotifier<int>(0);
  bool _busy = false;

  /// The last save's refusal, said in the sheet.
  Object? _saveError;

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  static String _initial(double? v, MeasurementKind k) =>
      v == null ? '' : Format.num(v, places: k.decimals);

  /// A stored custom value as it was written, whatever the field's
  /// decimals are now: rounding it to them would change it on save.
  static String _storedText(double v) => Format.num(v, places: 9);

  /// The text an edited entry's custom value starts with; null when the
  /// entry has none for [fieldId].
  String? _storedCustom(String fieldId) =>
      switch (widget.existing?.customValues[fieldId]) {
        final v? => _storedText(v),
        null => null,
      };

  void _changed() {
    _tick.value++;
    if (_saveError != null) setState(() => _saveError = null);
  }

  @override
  void dispose() {
    for (final c in _typed.values) {
      c.dispose();
    }
    for (final c in _custom.values) {
      c.dispose();
    }
    _notes.dispose();
    _tick.dispose();
    super.dispose();
  }

  TextEditingController _customController(MeasurementField f) =>
      _custom.putIfAbsent(
        f.id,
        () =>
            TextEditingController(text: _storedCustom(f.id) ?? '')
              ..addListener(_changed),
      );

  double? _typedValue(MeasurementKind k) =>
      switch (NumberInput.parse(_typed[k]!.text, decimals: k.decimals)) {
        NumberValue(:final value) => value,
        _ => null,
      };

  /// The fields offered: the live ones, and an archived one this entry
  /// already holds a value for (it may be kept or cleared, not added).
  List<MeasurementField> _shownFields(List<MeasurementField> all) => [
    for (final f in all)
      if (!f.archived ||
          (widget.existing?.customValues.containsKey(f.id) ?? false))
        f,
  ];

  /// The entry as typed, or null while any value is unreadable, out of
  /// range or breaks the blood pressure rule, or the notes are too long.
  /// Custom values whose field is not shown (not loaded, or unknown) are
  /// kept as they were: nothing is dropped unseen. A stored custom value
  /// left as it was is kept exactly, unchecked, as the database keeps it
  /// when its field's range or decimals changed since; an archived
  /// field's value is kept or removed, never changed.
  PatientMeasurement? _entry(AppLocalizations l10n, List<MeasurementField> f) {
    final values = <MeasurementKind, double>{};
    for (final k in MeasurementKind.values) {
      final text = _typed[k]!.text;
      if (measurementError(
            l10n,
            text,
            decimals: k.decimals,
            min: k.min,
            max: k.max,
          ) !=
          null) {
        return null;
      }
      if (_typedValue(k) case final v?) values[k] = v;
    }
    if (bloodPressureError(
          l10n,
          systolic: _typed[MeasurementKind.systolic]!.text,
          diastolic: _typed[MeasurementKind.diastolic]!.text,
        ) !=
        null) {
      return null;
    }
    final custom = {...?widget.existing?.customValues};
    for (final field in _shownFields(f)) {
      if (field.archived) {
        if (_removedArchived.contains(field.id)) custom.remove(field.id);
        continue;
      }
      final controller = _custom[field.id];
      if (controller == null) continue;
      final text = controller.text;
      if (text == _storedCustom(field.id)) continue;
      if (measurementError(
            l10n,
            text,
            decimals: field.decimals,
            min: field.minValue,
            max: field.maxValue,
          ) !=
          null) {
        return null;
      }
      switch (NumberInput.parse(text, decimals: field.decimals)) {
        case NumberValue(:final value):
          custom[field.id] = value;
        case _:
          custom.remove(field.id);
      }
    }
    final notes = _notes.text.trim();
    if (notes.length > maxNotes) return null;
    final base =
        widget.existing ??
        PatientMeasurement(
          id: '',
          patientId: widget.patientId,
          measuredOn: _on,
        );
    return PatientMeasurement(
      id: base.id,
      patientId: base.patientId,
      measuredOn: _on,
      values: values,
      customValues: custom,
      notes: notes.isEmpty ? null : notes,
      createdAt: base.createdAt,
    );
  }

  /// Validates and saves. Returns void on purpose: Save must never hold
  /// the write's Future. [_save] reports its own failure and never throws.
  void _submit(List<MeasurementField> fields) {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    if (!(_form.currentState?.validate() ?? false)) return;
    final entry = _entry(l10n, fields);
    if (entry == null || !entry.hasValue) return;
    unawaited(_save(entry));
  }

  Future<void> _save(PatientMeasurement entry) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(measurementsProvider(widget.patientId).notifier);
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _busy = true;
      _saveError = null;
    });
    final PatientMeasurement saved;
    try {
      saved = widget.existing == null
          ? await notifier.add(entry)
          : await notifier.edit(entry);
    } on Exception catch (e, s) {
      debugLog('measurement save failed: ${e.runtimeType}\n$s');
      recheckOnGateError(container, e);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _saveError = e;
      });
      return;
    }
    if (!mounted) return;
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            widget.existing == null
                ? l10n.patientsMeasurementSaved
                : l10n.measureEdited,
          ),
        ),
      );
    navigator.pop(saved);
  }

  /// Closes the sheet and deletes the entry, with Undo putting the same
  /// entry back.
  void _delete() {
    final existing = widget.existing;
    if (existing == null || _busy) return;
    Navigator.of(context).pop();
    deleteMeasurementWithUndo(context, ref, existing);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _on,
      // An old entry's day (or a clock set back) stays pickable.
      firstDate: _on.isBefore(DateTime(2000)) ? _on : DateTime(2000),
      lastDate: _on.isAfter(_today()) ? _on : _today(),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _on = picked;
      _saveError = null;
    });
    _tick.value++;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final fieldsAsync = ref.watch(measurementFieldsProvider);
    final fields = fieldsAsync.valueOrNull ?? const <MeasurementField>[];
    final editing = widget.existing != null;
    return PopScope(
      canPop: !_busy,
      child: InkSheetScaffold(
        title: editing ? l10n.measureSheetEdit : l10n.patientsNewMeasurement,
        trailing: editing
            ? InkIconButton(
                icon: InkIcons.trash,
                tooltip: l10n.measureDeleteEntry,
                color: c.dangerText,
                onPressed: _busy ? null : _delete,
              )
            : null,
        primary: ListenableBuilder(
          listenable: _tick,
          builder: (context, _) {
            final entry = _entry(l10n, fields);
            final ready = entry != null && entry.hasValue;
            return InkButton(
              label: editing
                  ? l10n.measureSaveChanges
                  : l10n.patientsSaveMeasurement,
              expand: true,
              busy: _busy,
              onPressed: ready && !_busy ? () => _submit(fields) : null,
            );
          },
        ),
        children: [
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkButton.secondary(
                  label: l10n.patientsMeasuredOn(
                    l10n.weekday(_on),
                    l10n.dayMonthYear(_on),
                  ),
                  icon: InkIcons.calendar,
                  expand: true,
                  onPressed: _busy ? null : () => unawaited(_pickDate()),
                ),
                for (final group in MeasurementGroup.values) ...[
                  _GroupHeader(group.label(l10n)),
                  _FieldGrid(
                    children: [
                      for (final k in MeasurementKind.of(group))
                        if (k != MeasurementKind.systolic &&
                            k != MeasurementKind.diastolic)
                          _ValueField(
                            key: ValueKey('measure-${k.column}'),
                            label: k.label(l10n),
                            unit: k.unitLabel(l10n),
                            controller: _typed[k]!,
                            decimals: k.decimals,
                            min: k.min,
                            max: k.max,
                          ),
                    ],
                  ),
                  if (group == MeasurementGroup.basic)
                    _Calculated(
                      tick: _tick,
                      line: () => _bmiLine(l10n),
                      keyName: 'measure-bmi',
                    ),
                  if (group == MeasurementGroup.circumferences)
                    _Calculated(
                      tick: _tick,
                      line: () => _whrLine(l10n),
                      keyName: 'measure-whr',
                    ),
                  if (group == MeasurementGroup.other) _bloodPressure(l10n),
                ],
                _GroupHeader(l10n.measureGroupCustom),
                ..._customSection(l10n, fieldsAsync),
                const SizedBox(height: InkSpace.s5),
                InkField(
                  key: const ValueKey('measure-notes'),
                  label: l10n.labelNotes,
                  controller: _notes,
                  maxLines: 3,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  validator: (v) =>
                      v.trim().length > maxNotes ? l10n.fieldTooLong : null,
                ),
                ListenableBuilder(
                  listenable: _tick,
                  builder: (context, _) {
                    final entry = _entry(l10n, fields);
                    if (entry == null || entry.hasValue) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsetsDirectional.only(
                        top: InkSpace.s3,
                      ),
                      child: Text(
                        l10n.patientsMeasurementEmpty,
                        style: t.caption.copyWith(color: c.inkMuted),
                      ),
                    );
                  },
                ),
                if (_saveError case final error?)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: InkSpace.s3),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        error is MeasurementFailure
                            ? describeError(error, l10n)
                            : l10n.widgetsFailureWithReason(
                                l10n.patientsMeasurementSaveFailed,
                                describeError(error, l10n),
                              ),
                        style: t.bodyStrong.copyWith(color: c.dangerText),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// "BMI 24.1 kg/m² · Normal weight", with the height it used; or what
  /// it needs.
  (String, String?) _bmiLine(AppLocalizations l10n) {
    final weight = _typedValue(MeasurementKind.weight);
    final own = _typedValue(MeasurementKind.height);
    final earlier = own == null ? _earlierHeight() : null;
    final height = own ?? earlier?.value ?? widget.recordHeightCm;
    final bmi = BodyMetrics.bmi(weightKg: weight, heightCm: height);
    if (bmi == null) return (l10n.measureBmiNeeds, null);
    final value = l10n.measureValueWithUnit(
      Format.ltr(Format.num(bmi)),
      l10n.unitBmi,
    );
    return (
      l10n.measureCalculatedValue(
        l10n.measureBmi,
        value,
        NutritionMath.bmiBand(bmi).label(l10n),
      ),
      own != null
          ? null
          : earlier != null
          ? l10n.measureBmiHeightFrom(l10n.dayMonthYear(earlier.on))
          : l10n.measureBmiHeightRecord,
    );
  }

  (String, String?) _whrLine(AppLocalizations l10n) {
    final whr = BodyMetrics.waistToHip(
      waistCm: _typedValue(MeasurementKind.waist),
      hipCm: _typedValue(MeasurementKind.hip),
    );
    if (whr == null) return (l10n.measureWhrNeeds, null);
    return (
      l10n.measureCalculatedPlain(
        l10n.measureWhr,
        Format.ltr(Format.num(whr, places: 2)),
      ),
      null,
    );
  }

  /// The latest height measured at another visit on or before this one's
  /// day.
  DatedValue? _earlierHeight() {
    final others = [
      for (final m
          in ref.read(measurementsProvider(widget.patientId)).valueOrNull ??
              const <PatientMeasurement>[])
        if (m.id != widget.existing?.id && !m.measuredOn.isAfter(_on)) m,
    ];
    return BodyMetrics.latest(others, MeasurementKind.height);
  }

  Widget _bloodPressure(AppLocalizations l10n) {
    final t = context.type;
    final c = context.ink;
    const sys = MeasurementKind.systolic;
    const dia = MeasurementKind.diastolic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: InkSpace.s4),
        Text(l10n.measureBloodPressure, style: t.bodyStrong),
        const SizedBox(height: InkSpace.s2),
        _FieldGrid(
          children: [
            for (final k in const [sys, dia])
              _ValueField(
                key: ValueKey('measure-${k.column}'),
                label: k.label(l10n),
                unit: k.unitLabel(l10n),
                controller: _typed[k]!,
                decimals: k.decimals,
                min: k.min,
                max: k.max,
              ),
          ],
        ),
        ListenableBuilder(
          listenable: _tick,
          builder: (context, _) {
            final error = bloodPressureError(
              l10n,
              systolic: _typed[sys]!.text,
              diastolic: _typed[dia]!.text,
            );
            if (error == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsetsDirectional.only(top: InkSpace.s2),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  error,
                  style: t.captionStrong.copyWith(color: c.dangerText),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  List<Widget> _customSection(
    AppLocalizations l10n,
    AsyncValue<List<MeasurementField>> fieldsAsync,
  ) {
    final t = context.type;
    final c = context.ink;
    final manage = Align(
      alignment: AlignmentDirectional.centerStart,
      child: InkButton.ghost(
        label: l10n.measureManageFields,
        icon: InkIcons.sliders,
        compact: true,
        onPressed: () => unawaited(showMeasurementFieldsSheet(context)),
      ),
    );
    return switch (fieldsAsync) {
      AsyncData(:final value) when _shownFields(value).isEmpty => [
        Text(
          l10n.measureNoCustomFields,
          style: t.body.copyWith(color: c.inkMuted),
        ),
        const SizedBox(height: InkSpace.s2),
        manage,
      ],
      AsyncData(:final value) => [
        _FieldGrid(
          children: [
            for (final f in _shownFields(value))
              if (f.archived)
                _ArchivedValue(
                  key: ValueKey('measure-custom-${f.id}'),
                  label: l10n.measureArchivedLabel(f.label),
                  value: _storedText(widget.existing!.customValues[f.id]!),
                  unit: f.unit.trim().isEmpty ? null : f.unit.trim(),
                  removed: _removedArchived.contains(f.id),
                  onToggle: _busy
                      ? null
                      : () {
                          setState(() {
                            if (!_removedArchived.remove(f.id)) {
                              _removedArchived.add(f.id);
                            }
                          });
                          _changed();
                        },
                )
              else
                _ValueField(
                  key: ValueKey('measure-custom-${f.id}'),
                  label: f.label,
                  unit: f.unit.trim().isEmpty ? null : f.unit.trim(),
                  controller: _customController(f),
                  decimals: f.decimals,
                  min: f.minValue,
                  max: f.maxValue,
                  unchecked: _storedCustom(f.id),
                ),
          ],
        ),
        const SizedBox(height: InkSpace.s2),
        manage,
      ],
      AsyncError(:final error) => [
        InkErrorInline(
          title: l10n.measureFieldsLoadFailed,
          error: error,
          onRetry: () => ref.invalidate(measurementFieldsProvider),
        ),
      ],
      _ => const [Skeleton(height: 72, radius: InkSpace.cardRadius)],
    };
  }
}

/// Deletes [m] at once, with Undo putting the same entry back (same id):
/// one tap on the bin must not cost a patient's record for good.
void deleteMeasurementWithUndo(
  BuildContext context,
  WidgetRef ref,
  PatientMeasurement m,
) {
  // Taken now: the row (and maybe the sheet) is gone when Undo is tapped.
  final notifier = ref.read(measurementsProvider(m.patientId).notifier);
  final l10n = AppLocalizations.of(context);
  launchInk(
    context,
    () => runInk(
      context,
      () => notifier.remove(m.id),
      success: l10n.patientsMeasurementDeleted,
      failure: l10n.failedDelete,
      onUndo: () => notifier.restore(m),
    ),
  );
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(
      top: InkSpace.s6,
      bottom: InkSpace.s3,
    ),
    child: Semantics(
      header: true,
      child: Text(title, style: context.type.section),
    ),
  );
}

/// Two fields a row on a phone, one with large text or a narrow sheet.
class _FieldGrid extends StatelessWidget {
  const _FieldGrid({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth >= 300 && !largeText(context) ? 2 : 1;
      const gap = InkSpace.s3;
      final width = (box.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: InkSpace.s3,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

/// One value in its unit: a decimal keypad, any keyboard's digits, and the
/// range said in words when it is not met.
class _ValueField extends StatelessWidget {
  const _ValueField({
    required this.label,
    required this.unit,
    required this.controller,
    required this.decimals,
    super.key,
    this.min,
    this.max,
    this.unchecked,
  });

  final String label;
  final String? unit;
  final TextEditingController controller;
  final int decimals;
  final double? min;
  final double? max;

  /// A stored value that is not checked again while it stays as it is
  /// (its field's range or decimals may have changed since).
  final String? unchecked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The unit is in the label too: a suffix only shows once the field
    // holds a value or has focus.
    return InkField(
      label: unit == null ? label : l10n.measureWithUnit(label, unit!),
      controller: controller,
      suffix: unit,
      keyboardType: decimals == 0
          ? TextInputType.number
          : const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      inputFormatters: [
        const AsciiDigitsFormatter(),
        LengthLimitingTextInputFormatter(12),
      ],
      validator: (v) => v == unchecked
          ? null
          : measurementError(
              l10n,
              v,
              decimals: decimals,
              min: min,
              max: max,
              unit: unit,
            ),
    );
  }
}

/// An archived field's stored value in an entry being edited: kept as it
/// was, or removed on save; never changed (the database takes no new
/// value for an archived field).
class _ArchivedValue extends StatelessWidget {
  const _ArchivedValue({
    required this.label,
    required this.value,
    required this.unit,
    required this.removed,
    required this.onToggle,
    super.key,
  });

  final String label;
  final String value;
  final String? unit;
  final bool removed;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final number = Format.ltr(value);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.sunken,
        borderRadius: InkSpace.cardRadius,
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(InkSpace.s3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: t.captionStrong.copyWith(color: c.inkMuted)),
            Text(
              unit == null ? number : l10n.measureValueWithUnit(number, unit!),
              style: t.bodyStrong.copyWith(
                color: removed ? c.inkMuted : null,
                decoration: removed ? TextDecoration.lineThrough : null,
              ),
            ),
            Semantics(
              liveRegion: true,
              child: Text(
                removed
                    ? l10n.measureArchivedRemoved
                    : l10n.measureArchivedKept,
                style: t.caption.copyWith(color: c.inkMuted),
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: InkButton.ghost(
                label: removed ? l10n.actionUndo : l10n.actionRemove,
                compact: true,
                onPressed: onToggle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A calculated value, read only, updated as the values it comes from are
/// typed.
class _Calculated extends StatelessWidget {
  const _Calculated({
    required this.tick,
    required this.line,
    required this.keyName,
  });

  final ValueNotifier<int> tick;
  final (String, String?) Function() line;
  final String keyName;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: InkSpace.s3),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.sunken,
          borderRadius: InkSpace.cardRadius,
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(InkSpace.s3),
          child: ListenableBuilder(
            listenable: tick,
            builder: (context, _) {
              final (main, source) = line();
              return Semantics(
                key: ValueKey(keyName),
                liveRegion: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.measureCalculated,
                      style: t.caption.copyWith(color: c.inkMuted),
                    ),
                    Text(main, style: t.bodyStrong),
                    if (source != null)
                      Text(
                        source,
                        style: t.caption.copyWith(color: c.inkMuted),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
