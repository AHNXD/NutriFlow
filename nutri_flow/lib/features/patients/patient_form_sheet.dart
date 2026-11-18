import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';

/// Adds or edits a patient record. Returns the saved patient, or null.
Future<Patient?> showPatientFormSheet(
  BuildContext context, {
  Patient? existing,
}) => showInkSheet<Patient>(
  context,
  fullHeight: true,
  builder: (_) => _PatientForm(existing: existing),
);

class _PatientForm extends ConsumerStatefulWidget {
  const _PatientForm({this.existing});
  final Patient? existing;
  @override
  ConsumerState<_PatientForm> createState() => _PatientFormState();
}

class _PatientFormState extends ConsumerState<_PatientForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(
    text: widget.existing?.fullName ?? '',
  );
  late final _phone = TextEditingController(text: widget.existing?.phone ?? '');
  late final _notes = TextEditingController(text: widget.existing?.notes ?? '');
  late PatientSex? _sex = widget.existing?.sex;
  late PatientGoal? _goal = widget.existing?.goal;
  late double? _height = widget.existing?.heightCm;
  late DateTime? _birth = widget.existing?.birthDate;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _notes.dispose();
    super.dispose();
  }

  String? _v(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _pickBirth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birth ?? DateTime(now.year - 30),
      firstDate: DateTime(1900),
      lastDate: now,
      initialEntryMode: DatePickerEntryMode.input,
    );
    if (picked == null || !mounted) return;
    setState(() => _birth = picked);
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    final value = Patient(
      id: widget.existing?.id ?? '',
      fullName: _name.text.trim(),
      sex: _sex,
      birthDate: _birth,
      heightCm: _height,
      goal: _goal,
      phone: _v(_phone),
      notes: _v(_notes),
      createdAt: widget.existing?.createdAt,
    );
    final n = ref.read(patientListProvider.notifier);
    Patient? saved;
    final nav = Navigator.of(context);
    final l10n = AppLocalizations.of(context);
    final ok = await runInk(
      context,
      () async => saved = widget.existing == null
          ? await n.create(value)
          : await n.updatePatient(value),
      success: widget.existing == null
          ? l10n.patientsAdded(value.fullName)
          : l10n.patientsRecordSaved(value.fullName),
      failure: l10n.patientsSaveFailed,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) nav.pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final birth = _birth;
    final age = birth == null
        ? null
        : Patient(id: '', fullName: '', birthDate: birth).ageOn(DateTime.now());
    final birthLabel = birth == null
        ? l10n.patientsBirthDate
        : age == null
        ? l10n.dayMonthYear(birth)
        : l10n.patientsBirthDateWithAge(l10n.dayMonthYear(birth), age);
    return Form(
      key: _form,
      child: InkSheetScaffold(
        title: widget.existing == null
            ? l10n.actionNewPatient
            : l10n.patientsRecordTitle,
        primary: InkButton(
          label: widget.existing == null
              ? l10n.patientsAddPatient
              : l10n.patientsSaveRecord,
          expand: true,
          busy: _busy,
          onPressed: _save,
        ),
        children: [
          InkField(
            label: l10n.labelName,
            controller: _name,
            required: true,
            autofocus: widget.existing == null,
            hint: l10n.patientsNameHint,
            textCapitalization: TextCapitalization.words,
            validator: (v) =>
                v.trim().length > 120 ? l10n.patientsNameTooLong : null,
          ),
          const SizedBox(height: InkSpace.s5),
          Text(l10n.labelSex, style: t.captionStrong),
          const SizedBox(height: InkSpace.s2),
          InkSegmented<PatientSex?>(
            semanticLabel: l10n.labelSex,
            segments: [
              (null, l10n.patientsSexUnspecified),
              for (final s in PatientSex.values) (s, s.label(l10n)),
            ],
            selected: _sex,
            onChanged: (v) => setState(() => _sex = v),
          ),
          const SizedBox(height: InkSpace.s5),
          Text(l10n.labelGoal, style: t.captionStrong),
          const SizedBox(height: InkSpace.s2),
          Wrap(
            spacing: InkSpace.s2,
            runSpacing: InkSpace.s2,
            children: [
              for (final g in PatientGoal.values)
                InkChip(
                  label: g.label(l10n),
                  selected: _goal == g,
                  onTap: () => setState(() => _goal = _goal == g ? null : g),
                ),
            ],
          ),
          const SizedBox(height: InkSpace.s5),
          Row(
            children: [
              Expanded(
                child: InkButton.secondary(
                  label: birthLabel,
                  icon: InkIcons.calendar,
                  expand: true,
                  onPressed: _pickBirth,
                ),
              ),
              if (birth != null)
                InkIconButton(
                  icon: InkIcons.close,
                  tooltip: l10n.patientsClearBirthDate,
                  onPressed: () => setState(() => _birth = null),
                ),
            ],
          ),
          const SizedBox(height: InkSpace.s4),
          InkStepper(
            label: l10n.labelHeight,
            unit: l10n.patientsHeightUnit,
            value: _height,
            min: 40,
            max: 260,
            onChanged: (v) =>
                setState(() => _height = v == null || v < 40 ? null : v),
          ),
          const SizedBox(height: InkSpace.s5),
          InkField(
            label: l10n.labelPhone,
            controller: _phone,
            keyboardType: TextInputType.phone,
            validator: (v) =>
                v.trim().length > 40 ? l10n.patientsPhoneTooLong : null,
          ),
          const SizedBox(height: InkSpace.s4),
          InkField(
            label: l10n.labelNotes,
            controller: _notes,
            minLines: 2,
            maxLines: 5,
          ),
          if (widget.existing == null) ...[
            const SizedBox(height: InkSpace.s3),
            Text(
              l10n.patientsPlanAfterSave,
              style: t.caption.copyWith(color: c.inkMuted),
            ),
          ],
        ],
      ),
    );
  }
}
