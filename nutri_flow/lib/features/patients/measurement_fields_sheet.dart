import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/measurement_field.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/core/text/number_input.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/data/providers/session_gate_observer.dart';
import 'package:nutri_flow/data/repositories/patient_repository.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// The dietitian's own measurement fields: add one, rename it, set its
/// unit, decimals and range, archive it (it leaves the entry sheet; past
/// values stay in the history) or bring it back.
Future<void> showMeasurementFieldsSheet(BuildContext context) =>
    showInkSheet<void>(
      context,
      fullHeight: true,
      builder: (_) => const MeasurementFieldsSheet(),
    );

/// Adds a field, or edits [existing]. Returns the saved field, or null
/// when closed.
Future<MeasurementField?> showMeasurementFieldForm(
  BuildContext context, {
  MeasurementField? existing,
}) => showInkSheet<MeasurementField>(
  context,
  builder: (_) => MeasurementFieldForm(existing: existing),
);

/// "kg · 1 decimal place · 0 to 100", what a field accepts.
String fieldSummary(AppLocalizations l10n, MeasurementField f) {
  final lo = f.minValue == null ? null : Format.num(f.minValue!, places: 2);
  final hi = f.maxValue == null ? null : Format.num(f.maxValue!, places: 2);
  return [
    if (f.unit.trim().isEmpty) l10n.measureFieldNoUnit else f.unit.trim(),
    l10n.measureFieldDecimalsCount(f.decimals),
    if (lo != null && hi != null)
      l10n.measureFieldRange(lo, hi)
    else if (lo != null)
      l10n.measureAtLeast(lo)
    else if (hi != null)
      l10n.measureAtMost(hi),
  ].join(' · ');
}

class MeasurementFieldsSheet extends ConsumerStatefulWidget {
  const MeasurementFieldsSheet({super.key});

  @override
  ConsumerState<MeasurementFieldsSheet> createState() =>
      _MeasurementFieldsSheetState();
}

class _MeasurementFieldsSheetState
    extends ConsumerState<MeasurementFieldsSheet> {
  /// What the last archive or restore did (or why it failed), said in the
  /// sheet: a snackbar would sit hidden behind it. An archived field is
  /// brought back with its Restore button, in the list below.
  ({String text, bool failed})? _notice;

  /// Returns void on purpose: a tap never holds the write's Future.
  void _run(
    Future<void> Function() action, {
    required String success,
    required String failure,
  }) {
    unawaited(_runAsync(action, success: success, failure: failure));
  }

  Future<void> _runAsync(
    Future<void> Function() action, {
    required String success,
    required String failure,
  }) async {
    final l10n = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      await action();
    } on Exception catch (e, s) {
      debugLog('measurement field change failed: ${e.runtimeType}\n$s');
      recheckOnGateError(container, e);
      if (!mounted) return;
      setState(
        () => _notice = (
          text: l10n.widgetsFailureWithReason(failure, describeError(e, l10n)),
          failed: true,
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _notice = (text: success, failed: false));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final fields = ref.watch(measurementFieldsProvider);
    final list = fields.valueOrNull;
    final active = list?.where((f) => !f.archived).length ?? 0;
    final kept = list?.length ?? 0;
    final full = kept >= MeasurementField.maxKept
        ? l10n.measureFieldKeptLimit(MeasurementField.maxKept)
        : active >= MeasurementField.maxActive
        ? l10n.measureFieldLimit(MeasurementField.maxActive)
        : null;
    return InkSheetScaffold(
      title: l10n.measureFieldsTitle,
      subtitle: l10n.measureFieldsSubtitle,
      primary: InkButton(
        label: l10n.measureFieldAdd,
        icon: InkIcons.plus,
        expand: true,
        onPressed: list == null || full != null
            ? null
            : () => unawaited(showMeasurementFieldForm(context)),
      ),
      children: switch (fields) {
        AsyncData(:final value) when value.isEmpty => [
          InkEmpty(line: l10n.measureFieldsEmpty),
        ],
        AsyncData(:final value) => [
          if (full != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: InkSpace.s3),
              child: Text(
                full,
                style: t.bodyStrong.copyWith(color: c.inkMuted),
              ),
            ),
          if (_notice case final notice?)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: InkSpace.s3),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  notice.text,
                  style: t.bodyStrong.copyWith(
                    color: notice.failed ? c.dangerText : c.inkMuted,
                  ),
                ),
              ),
            ),
          ..._groups(context, l10n, value),
        ],
        AsyncError(:final error) => [
          InkErrorInline(
            title: l10n.measureFieldsLoadFailed,
            error: error,
            onRetry: () => ref.invalidate(measurementFieldsProvider),
          ),
        ],
        _ => const [
          DelayedReveal(
            child: Skeleton(height: 168, radius: InkSpace.tileRadius),
          ),
        ],
      },
    );
  }

  List<Widget> _groups(
    BuildContext context,
    AppLocalizations l10n,
    List<MeasurementField> all,
  ) {
    final c = context.ink;
    final notifier = ref.read(measurementFieldsProvider.notifier);
    final live = [
      for (final f in all)
        if (!f.archived) f,
    ];
    final archived = [
      for (final f in all)
        if (f.archived) f,
    ];
    return [
      if (live.isNotEmpty)
        InkGroup(
          children: [
            for (final f in live)
              InkRow(
                key: ValueKey('field-${f.id}'),
                title: f.label,
                subtitle: fieldSummary(l10n, f),
                onTap: () =>
                    unawaited(showMeasurementFieldForm(context, existing: f)),
                trailing: InkIconButton(
                  icon: InkIcons.bookmark,
                  tooltip: l10n.measureFieldArchive(f.label),
                  color: c.inkMuted,
                  onPressed: () => _run(
                    () => notifier.archive(f),
                    success: l10n.measureFieldArchivedDone,
                    failure: l10n.measureFieldArchiveFailed,
                  ),
                ),
              ),
          ],
        ),
      if (archived.isNotEmpty) ...[
        InkSectionHeader(l10n.measureFieldsArchived, top: InkSpace.s6),
        InkGroup(
          children: [
            for (final f in archived)
              InkRow(
                key: ValueKey('field-${f.id}'),
                title: f.label,
                subtitle: fieldSummary(l10n, f),
                trailing: InkIconButton(
                  icon: InkIcons.undo,
                  tooltip: l10n.measureFieldRestore(f.label),
                  onPressed: () => _run(
                    () => notifier.unarchive(f),
                    success: l10n.measureFieldRestored,
                    failure: l10n.measureFieldRestoreFailed,
                  ),
                ),
              ),
          ],
        ),
      ],
    ];
  }
}

const ValueKey<String> _minKey = ValueKey('field-min');
const ValueKey<String> _maxKey = ValueKey('field-max');

class MeasurementFieldForm extends ConsumerStatefulWidget {
  const MeasurementFieldForm({super.key, this.existing});

  final MeasurementField? existing;

  @override
  ConsumerState<MeasurementFieldForm> createState() =>
      _MeasurementFieldFormState();
}

class _MeasurementFieldFormState extends ConsumerState<MeasurementFieldForm> {
  final _form = GlobalKey<FormState>();
  late final _label = TextEditingController(text: widget.existing?.label);
  late final _unit = TextEditingController(text: widget.existing?.unit);
  late final _min = TextEditingController(
    text: _num(widget.existing?.minValue),
  );
  late final _max = TextEditingController(
    text: _num(widget.existing?.maxValue),
  );
  late int _decimals = widget.existing?.decimals ?? 1;
  bool _busy = false;
  Object? _saveError;

  static String _num(double? v) => v == null ? '' : Format.num(v, places: 2);

  @override
  void dispose() {
    _label.dispose();
    _unit.dispose();
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  static double? _value(String text) =>
      switch (NumberInput.parse(text, decimals: 2)) {
        NumberValue(:final value) => value,
        _ => null,
      };

  String? _boundError(AppLocalizations l10n, String text) =>
      switch (NumberInput.parse(text, decimals: 2)) {
        NumberEmpty() => null,
        NumberInvalid() => l10n.measureInvalidNumber,
        NumberTooPrecise() => l10n.measureTooManyDecimals(2),
        NumberValue(:final value) when value > 1e9 => l10n.measureInvalidNumber,
        NumberValue() => null,
      };

  /// Validates and saves. Returns void on purpose: Save never holds the
  /// write's Future; [_save] reports its own failure.
  void _submit() {
    if (_busy) return;
    if (!(_form.currentState?.validate() ?? false)) return;
    unawaited(_save());
  }

  Future<void> _save() async {
    final navigator = Navigator.of(context);
    final notifier = ref.read(measurementFieldsProvider.notifier);
    final container = ProviderScope.containerOf(context, listen: false);
    final min = _value(_min.text);
    final max = _value(_max.text);
    final base = widget.existing ?? const MeasurementField(id: '', label: '');
    final field = base.copyWith(
      label: _label.text.trim(),
      unit: _unit.text.trim(),
      decimals: _decimals,
      minValue: min,
      maxValue: max,
      clearMin: min == null,
      clearMax: max == null,
    );
    setState(() {
      _busy = true;
      _saveError = null;
    });
    final MeasurementField saved;
    try {
      saved = widget.existing == null
          ? await notifier.add(field)
          : await notifier.save(field);
    } on Exception catch (e, s) {
      debugLog('measurement field save failed: ${e.runtimeType}\n$s');
      recheckOnGateError(container, e);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _saveError = e;
      });
      return;
    }
    // No snackbar: it would sit behind the list of fields, which shows
    // the saved field itself.
    if (!mounted) return;
    navigator.pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final error = _saveError;
    final duplicate =
        error is MeasurementFailure &&
        error.code == MeasurementFailureCode.duplicateLabel;
    return PopScope(
      canPop: !_busy,
      child: InkSheetScaffold(
        title: widget.existing == null
            ? l10n.measureFieldNew
            : l10n.measureFieldEdit,
        primary: InkButton(
          label: l10n.measureFieldSave,
          expand: true,
          busy: _busy,
          onPressed: _busy ? null : _submit,
        ),
        children: [
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkField(
                  key: const ValueKey('field-name'),
                  label: l10n.measureFieldName,
                  hint: l10n.measureFieldNameHint,
                  controller: _label,
                  required: true,
                  textInputAction: TextInputAction.next,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(MeasurementField.maxLabel),
                  ],
                  errorText: duplicate ? l10n.measureDuplicateLabel : null,
                  onChanged: (_) {
                    if (_saveError != null) setState(() => _saveError = null);
                  },
                  validator: (v) => v.trim().length > MeasurementField.maxLabel
                      ? l10n.fieldTooLong
                      : null,
                ),
                const SizedBox(height: InkSpace.s4),
                InkField(
                  key: const ValueKey('field-unit'),
                  label: l10n.measureFieldUnit,
                  hint: l10n.measureFieldUnitHint,
                  controller: _unit,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.none,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(MeasurementField.maxUnit),
                  ],
                  validator: (v) => v.trim().length > MeasurementField.maxUnit
                      ? l10n.fieldTooLong
                      : null,
                ),
                const SizedBox(height: InkSpace.s4),
                Text(l10n.measureFieldDecimals, style: t.captionStrong),
                const SizedBox(height: InkSpace.s2),
                InkSegmented<int>(
                  semanticLabel: l10n.measureFieldDecimals,
                  segments: [
                    for (var d = 0; d <= MeasurementField.maxDecimals; d++)
                      (d, '$d'),
                  ],
                  selected: _decimals,
                  onChanged: (d) => setState(() => _decimals = d),
                ),
                const SizedBox(height: InkSpace.s4),
                for (final (label, controller, isMin) in [
                  (l10n.measureFieldMin, _min, true),
                  (l10n.measureFieldMax, _max, false),
                ]) ...[
                  InkField(
                    key: isMin ? _minKey : _maxKey,
                    label: label,
                    controller: controller,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      const AsciiDigitsFormatter(),
                      LengthLimitingTextInputFormatter(12),
                    ],
                    validator: (v) {
                      final own = _boundError(l10n, v);
                      if (own != null || !isMin) return own;
                      final lo = _value(v);
                      final hi = _value(_max.text);
                      return lo != null && hi != null && lo >= hi
                          ? l10n.measureFieldMinBelowMax
                          : null;
                    },
                  ),
                  const SizedBox(height: InkSpace.s3),
                ],
                Text(
                  l10n.measureFieldRangeHelp,
                  style: t.caption.copyWith(color: c.inkMuted),
                ),
                if (error != null && !duplicate)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: InkSpace.s3),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        error is MeasurementFailure
                            ? describeError(error, l10n)
                            : l10n.widgetsFailureWithReason(
                                l10n.measureFieldSaveFailed,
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
}
