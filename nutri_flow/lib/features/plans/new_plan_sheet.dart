import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_style.dart';
import 'package:nutri_flow/core/models/plan_targets.dart';
import 'package:nutri_flow/core/text/fold.dart';
import 'package:nutri_flow/data/providers/dietitian_profile_providers.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/data/providers/session_providers.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/plan_style_picker.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';
import 'package:uuid/uuid.dart';

/// Creates a plan (and, for a name typed fresh, its patient record).
/// Returns the new plan's id, or null if dismissed.
Future<String?> showNewPlanSheet(
  BuildContext context, {
  bool newPatient = false,
  String? patientId,
  PlanTargets? targets,
}) => showInkSheet<String>(
  context,
  fullHeight: true,
  builder: (_) => _NewPlanSheet(
    newPatient: newPatient,
    patientId: patientId,
    targets: targets,
  ),
);

class _NewPlanSheet extends ConsumerStatefulWidget {
  const _NewPlanSheet({
    required this.newPatient,
    required this.patientId,
    required this.targets,
  });

  final bool newPatient;
  final String? patientId;
  final PlanTargets? targets;

  @override
  ConsumerState<_NewPlanSheet> createState() => _NewPlanSheetState();
}

class _NewPlanSheetState extends ConsumerState<_NewPlanSheet> {
  final _form = GlobalKey<FormState>();
  final _patient = TextEditingController();

  /// The chosen existing patient; null while a new name is being typed.
  late String? _patientId = widget.patientId;

  /// The name [_patientId] was chosen under, when known. Editing the name
  /// away from it means a different person, so the link is dropped.
  String? _chosenName;
  final _notes = TextEditingController();
  final _fastingNotes = TextEditingController();
  double? _days = 7;
  bool _fasting = false;
  double? _fastingHours = 16;
  bool _typingName = false;
  bool _otherDays = false;
  final _search = TextEditingController();
  bool _busy = false;

  /// Recipes unless chosen otherwise: what every plan was before styles.
  PlanStyle _style = PlanStyle.recipes;

  @override
  void initState() {
    super.initState();
    // Existing patients are offered first unless this is explicitly a
    // new patient; with no patients yet, the name field shows anyway.
    _typingName = widget.newPatient;
  }

  @override
  void dispose() {
    for (final c in [_patient, _notes, _fastingNotes, _search]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _text(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  /// The plan length as entered, or null while the field holds none.
  int? get _durationDays {
    final days = _days?.round();
    return days != null && days >= 1 ? days.clamp(1, 31) : null;
  }

  /// The fasting window as entered, or null while the field holds none.
  int? get _fastingWindow {
    final hours = _fastingHours?.round();
    return hours != null && hours >= 1 ? hours.clamp(1, 24) : null;
  }

  /// What the plan is missing before it can be created; the button stays
  /// off until then, so nothing is saved with a value nobody typed.
  bool get _ready =>
      _patient.text.trim().isNotEmpty &&
      _durationDays != null &&
      (!_fasting || _fastingWindow != null);

  void _submit() {
    if (_busy) return;
    // runInk reports a failed save; nothing here throws.
    unawaited(_create());
  }

  Future<void> _create() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    if (_patient.text.trim().isEmpty) {
      setState(() => _typingName = true);
      return;
    }
    final days = _durationDays;
    final hours = _fasting ? _fastingWindow : null;
    if (days == null || (_fasting && hours == null)) return;
    setState(() => _busy = true);
    String? createdId;
    final targets = widget.targets;
    final name = _patient.text.trim();
    final dietitian = _dietitianName();
    final failure = AppLocalizations.of(context).plansCreateFailed;
    final ok = await runInk(context, () async {
      // A new name becomes a patient record first, so the plan links to it.
      // It is kept as the chosen patient at once: if the plan then fails,
      // trying again reuses the record instead of adding a second one.
      var patientId = _patientId;
      if (patientId == null) {
        final patient = await ref
            .read(patientListProvider.notifier)
            .create(Patient(id: '', fullName: name));
        patientId = patient.id;
        if (mounted) {
          setState(() {
            _patientId = patient.id;
            _chosenName = name;
          });
        }
      }
      final created = await ref
          .read(planWriterProvider)
          .create(
            Plan(
              id: const Uuid().v4(),
              patientId: patientId,
              targetKcal: targets?.kcal,
              targetProteinG: targets?.proteinG,
              targetCarbG: targets?.carbG,
              targetFatG: targets?.fatG,
              patientName: name,
              dietitianName: dietitian,
              durationDays: days,
              fastingHours: hours,
              fastingNotes: _fasting ? _text(_fastingNotes) : null,
              generalNotes: _text(_notes),
              pdfLayout: freshInkLayoutId,
              style: _style,
            ),
          );
      createdId = created.id;
    }, failure: failure);
    if (!mounted) return;
    setState(() => _busy = false);
    final id = createdId;
    if (ok && id != null) Navigator.of(context).pop(id);
  }

  /// The name printed on the plan: the clinic profile's (the admin sets
  /// it), else the account's. Not editable here, and the database sets it
  /// from the profile anyway (migration 20261120100000_profile_admin_only).
  String _dietitianName() {
    final profile = ref.read(dietitianProfileProvider).valueOrNull?.name;
    if (profile != null && profile.trim().isNotEmpty) return profile.trim();
    return ref.read(currentAccountProvider)?.fullName.trim() ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    // Watched so the line below follows a profile that loads late.
    ref
      ..watch(dietitianProfileProvider)
      ..watch(currentAccountProvider);
    final dietitian = _dietitianName();
    // Patient records only (one per person), newest first: their plans are
    // not needed to pick one, and every plan would be far more to load.
    final patients = [...?ref.watch(patientListProvider).valueOrNull]
      ..sort(_newestFirst);
    // A patient passed in (from their profile or the calculator) fills the
    // name once the list has loaded.
    if (_patientId != null && _patient.text.isEmpty) {
      final match = patients.where((p) => p.id == _patientId).firstOrNull;
      if (match != null) {
        _patient.text = match.fullName;
        _chosenName = match.fullName;
      }
    }
    final hasPatient = _patient.text.trim().isNotEmpty;
    final matches = [
      for (final p in patients)
        if (Fold.matches(p.fullName, _search.text)) p,
    ];
    // The patient the plan is for stays in view (selected) even when it is
    // not among the first twelve matches, so it is never planned blind.
    final chosen = patients.where((p) => p.id == _patientId).firstOrNull;
    final shown = matches.take(12).toList();
    if (chosen != null && !shown.contains(chosen)) {
      shown.insert(0, chosen);
      if (shown.length > 12) shown.removeLast();
    }

    return Form(
      key: _form,
      child: InkSheetScaffold(
        title: widget.newPatient ? l10n.actionNewPatient : l10n.actionNewPlan,
        subtitle: l10n.plansNewSubtitle,
        primary: InkButton(
          label: l10n.plansCreate,
          expand: true,
          busy: _busy,
          onPressed: _ready ? _submit : null,
        ),
        children: [
          if (widget.targets case final targets?) ...[
            InkTile.card(
              tone: InkTileTone.brand,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.plansFromCalculator,
                    style: t.captionStrong.copyWith(color: c.onBrandMuted),
                  ),
                  const SizedBox(height: InkSpace.s1),
                  Text(
                    l10n.plansKcalPerDay(targets.kcal),
                    style: t.number.copyWith(color: c.onBrandAccent),
                  ),
                  if (targets.proteinG != null)
                    Text(
                      l10n.plansMacroLine(
                        targets.proteinG ?? 0,
                        targets.carbG ?? 0,
                        targets.fatG ?? 0,
                      ),
                      style: t.caption.copyWith(color: c.onBrand),
                    ),
                ],
              ),
            ),
            const SizedBox(height: InkSpace.s5),
          ],
          if (!_typingName && patients.isNotEmpty) ...[
            Text(l10n.plansWhoFor, style: t.captionStrong),
            const SizedBox(height: InkSpace.s2),
            if (patients.length > 6) ...[
              InkSearchField(
                controller: _search,
                hint: l10n.plansSearchPatient,
                inSheet: true,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: InkSpace.s3),
            ],
            Wrap(
              spacing: InkSpace.s2,
              runSpacing: InkSpace.s2,
              children: [
                for (final p in shown)
                  InkChip(
                    label: p.fullName,
                    selected: _patientId == p.id,
                    onTap: () => setState(() {
                      _patientId = p.id;
                      _chosenName = p.fullName;
                      _patient.text = p.fullName;
                    }),
                  ),
                InkChip(
                  label: l10n.actionNewPatient,
                  selected: false,
                  onTap: () => setState(() {
                    _patient.clear();
                    _patientId = null;
                    _chosenName = null;
                    _typingName = true;
                  }),
                ),
              ],
            ),
            if (!hasPatient)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: InkSpace.s2),
                child: Text(
                  l10n.plansPickPatient,
                  style: t.caption.copyWith(color: c.inkMuted),
                ),
              ),
          ] else
            InkField(
              label: l10n.plansPatientName,
              controller: _patient,
              required: true,
              autofocus: widget.newPatient,
              hint: l10n.plansPatientNameHint,
              // "Create" is enabled by a name: rebuild as it is typed.
              // A name edited away from the chosen patient's is a different
              // person. With no name known for the link (the patient list
              // has not loaded), any typed name is. A typed name keeps this
              // field in view: the list arriving later must not swap it for
              // chips with none selected, hiding who the plan is for.
              onChanged: (text) => setState(() {
                if (text.trim().isNotEmpty) _typingName = true;
                if (_patientId != null && text.trim() != _chosenName) {
                  _patientId = null;
                  _chosenName = null;
                }
              }),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
            ),
          const SizedBox(height: InkSpace.s6),
          Text(l10n.plansDuration, style: t.captionStrong),
          const SizedBox(height: InkSpace.s2),
          Wrap(
            spacing: InkSpace.s2,
            runSpacing: InkSpace.s2,
            children: [
              for (final d in const [7, 14, 21, 30])
                InkChip(
                  label: l10n.days(d),
                  selected: !_otherDays && _days?.round() == d,
                  onTap: () => setState(() {
                    _otherDays = false;
                    _days = d.toDouble();
                  }),
                ),
              InkChip(
                label: l10n.plansOtherDuration,
                selected: _otherDays,
                onTap: () => setState(() => _otherDays = true),
              ),
            ],
          ),
          if (_otherDays) ...[
            const SizedBox(height: InkSpace.s3),
            InkStepper(
              label: l10n.plansDayCount,
              value: _days,
              unit: l10n.plansDayCountUnit,
              min: 1,
              max: 31,
              onChanged: (v) => setState(() => _days = v),
            ),
          ],
          if (_durationDays == null)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: InkSpace.s2),
              child: Text(
                l10n.plansDurationMin,
                style: t.caption.copyWith(color: c.dangerText),
              ),
            ),
          const SizedBox(height: InkSpace.s6),
          PlanStylePicker(
            value: _style,
            onChanged: (s) => setState(() => _style = s),
          ),
          const SizedBox(height: InkSpace.s6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _fasting,
            onChanged: (v) => setState(() => _fasting = v),
            title: Text(l10n.plansFasting, style: t.bodyStrong),
            subtitle: Text(
              l10n.plansFastingSubtitle,
              style: t.caption.copyWith(color: c.inkMuted),
            ),
          ),
          if (_fasting) ...[
            const SizedBox(height: InkSpace.s2),
            InkStepper(
              label: l10n.plansFastingHoursLabel,
              value: _fastingHours,
              unit: l10n.plansHoursUnit,
              min: 1,
              max: 24,
              onChanged: (v) => setState(() => _fastingHours = v),
            ),
            if (_fastingWindow == null)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: InkSpace.s2),
                child: Text(
                  l10n.plansFastingHoursMin,
                  style: t.caption.copyWith(color: c.dangerText),
                ),
              ),
            const SizedBox(height: InkSpace.s4),
            InkField(
              label: l10n.plansFastingNotes,
              controller: _fastingNotes,
              minLines: 2,
              maxLines: 3,
              hint: l10n.plansFastingNotesHint,
            ),
          ],
          const SizedBox(height: InkSpace.s6),
          InkField(
            label: l10n.plansGeneralNotes,
            controller: _notes,
            minLines: 2,
            maxLines: 6,
            helper: l10n.plansGeneralNotesHelper,
          ),
          const SizedBox(height: InkSpace.s6),
          if (dietitian.isNotEmpty)
            Text.rich(
              TextSpan(
                text: l10n.plansDietitianPrefix,
                style: t.body.copyWith(color: c.inkMuted),
                children: [TextSpan(text: dietitian, style: t.bodyStrong)],
              ),
            ),
        ],
      ),
    );
  }
}

/// Newest record first; one with no date after, then by name.
int _newestFirst(Patient a, Patient b) {
  final da = a.createdAt;
  final db = b.createdAt;
  if (da != null && db != null && da != db) return db.compareTo(da);
  if ((da == null) != (db == null)) return da == null ? 1 : -1;
  return Fold.of(a.fullName).compareTo(Fold.of(b.fullName));
}
