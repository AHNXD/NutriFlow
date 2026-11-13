import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../models/plan.dart';
import '../../../providers/dietitian_profile_providers.dart';
import '../../../providers/plan_providers.dart';
import '../../components/buttons.dart';
import '../../components/controls.dart';
import '../../components/sheets.dart';
import '../../components/states.dart';
import '../../components/surfaces.dart';
import '../../data/derived.dart';
import '../../theme/ink_tokens.dart';
import '../../util/format.dart';

/// The PDF design new v2 plans start in (see NutriFlow-backend layouts).
const freshInkLayoutId = 'fresh_ink';

/// Creates a plan. Returns the new plan's id, or null if dismissed.
Future<String?> showNewPlanSheet(
  BuildContext context, {
  bool newPatient = false,
  String? patientName,
  String? notes,
}) => showInkSheet<String>(
  context,
  fullHeight: true,
  builder: (_) => _NewPlanSheet(
    newPatient: newPatient,
    patientName: patientName,
    notes: notes,
  ),
);

class _NewPlanSheet extends ConsumerStatefulWidget {
  const _NewPlanSheet({
    required this.newPatient,
    required this.patientName,
    required this.notes,
  });

  final bool newPatient;
  final String? patientName;
  final String? notes;

  @override
  ConsumerState<_NewPlanSheet> createState() => _NewPlanSheetState();
}

class _NewPlanSheetState extends ConsumerState<_NewPlanSheet> {
  final _form = GlobalKey<FormState>();
  late final _patient = TextEditingController(text: widget.patientName ?? '');
  final _dietitian = TextEditingController();
  late final _notes = TextEditingController(text: widget.notes ?? '');
  final _fastingNotes = TextEditingController();
  double? _days = 7;
  bool _fasting = false;
  double? _fastingHours = 16;
  bool _typingName = false;
  bool _otherDays = false;
  final _search = TextEditingController();
  bool _editDietitian = false;
  bool _prefilled = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Existing patients are offered first unless this is explicitly a
    // new patient; with no patients yet, the name field shows anyway.
    _typingName = widget.newPatient;
  }

  @override
  void dispose() {
    for (final c in [_patient, _dietitian, _notes, _fastingNotes, _search]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _text(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _create() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    if (_patient.text.trim().isEmpty) {
      setState(() => _typingName = true);
      return;
    }
    setState(() => _busy = true);
    Plan? created;
    final ok = await runInk(context, () async {
      created = await ref
          .read(planListProvider.notifier)
          .create(
            Plan(
              id: const Uuid().v4(),
              patientName: _patient.text.trim(),
              dietitianName: _dietitian.text.trim(),
              durationDays: (_days ?? 7).round().clamp(1, 31),
              fastingHours: _fasting
                  ? _fastingHours?.round().clamp(1, 24)
                  : null,
              fastingNotes: _fasting ? _text(_fastingNotes) : null,
              generalNotes: _text(_notes),
              pdfLayout: freshInkLayoutId,
            ),
          );
    }, failure: 'تعذّر إنشاء الخطة.');
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(created!.id);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    final profile = ref.watch(dietitianProfileProvider).valueOrNull;
    if (!_prefilled && profile?.name != null && _dietitian.text.isEmpty) {
      _prefilled = true;
      _dietitian.text = profile!.name!;
    }
    final patients = ref.watch(patientsProvider).valueOrNull ?? const [];
    final dietitianMissing = _dietitian.text.trim().isEmpty;
    final hasPatient = _patient.text.trim().isNotEmpty;
    final matches = [
      for (final p in patients)
        if (Fold.matches(p.name, _search.text)) p,
    ];

    return Form(
      key: _form,
      child: InkSheetScaffold(
        title: widget.newPatient ? 'مريض جديد' : 'خطة جديدة',
        subtitle: 'تُنشأ الأيام فارغة، ثم تبنيها وجبةً وجبة.',
        primary: InkButton(
          label: 'إنشاء الخطة',
          expand: true,
          busy: _busy,
          onPressed: hasPatient ? _create : null,
        ),
        children: [
          if (widget.notes != null && widget.notes!.isNotEmpty) ...[
            InkTile.card(
              tone: InkTileTone.brand,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'من الحساب السريع · يُحفظ في ملاحظات الخطة',
                    style: t.captionStrong.copyWith(color: c.onBrandMuted),
                  ),
                  const SizedBox(height: InkSpace.s1),
                  Text(widget.notes!, style: t.body.copyWith(color: c.onBrand)),
                ],
              ),
            ),
            const SizedBox(height: InkSpace.s5),
          ],
          if (!_typingName && patients.isNotEmpty) ...[
            Text('لمن الخطة؟', style: t.captionStrong),
            const SizedBox(height: InkSpace.s2),
            if (patients.length > 6) ...[
              InkSearchField(
                controller: _search,
                hint: 'ابحث عن مريض',
                inSheet: true,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: InkSpace.s3),
            ],
            Wrap(
              spacing: InkSpace.s2,
              runSpacing: InkSpace.s2,
              children: [
                for (final p in matches.take(12))
                  InkChip(
                    label: p.name,
                    selected: Fold.of(_patient.text) == p.key,
                    onTap: () => setState(() => _patient.text = p.name),
                  ),
                InkChip(
                  label: 'مريض جديد',
                  selected: false,
                  onTap: () => setState(() {
                    _patient.clear();
                    _typingName = true;
                  }),
                ),
              ],
            ),
            if (!hasPatient)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: InkSpace.s2),
                child: Text(
                  'اختر مريضًا أو أضف اسمًا جديدًا.',
                  style: t.caption.copyWith(color: c.inkMuted),
                ),
              ),
          ] else
            InkField(
              label: 'اسم المريض',
              controller: _patient,
              required: true,
              autofocus: widget.newPatient,
              hint: 'مثال: سارة أحمد',
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
            ),
          const SizedBox(height: InkSpace.s6),
          Text('مدة الخطة', style: t.captionStrong),
          const SizedBox(height: InkSpace.s2),
          Wrap(
            spacing: InkSpace.s2,
            runSpacing: InkSpace.s2,
            children: [
              for (final d in const [7, 14, 21, 30])
                InkChip(
                  label: Fmt.days(d),
                  selected: !_otherDays && _days?.round() == d,
                  onTap: () => setState(() {
                    _otherDays = false;
                    _days = d.toDouble();
                  }),
                ),
              InkChip(
                label: 'مدة أخرى',
                selected: _otherDays,
                onTap: () => setState(() => _otherDays = true),
              ),
            ],
          ),
          if (_otherDays) ...[
            const SizedBox(height: InkSpace.s3),
            InkStepper(
              label: 'عدد الأيام',
              value: _days,
              unit: 'يوم · من 1 إلى 31',
              min: 1,
              max: 31,
              onChanged: (v) => setState(() => _days = v),
            ),
          ],
          if ((_days ?? 0) < 1)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: InkSpace.s2),
              child: Text(
                'المدة يوم واحد على الأقل.',
                style: t.caption.copyWith(color: c.dangerText),
              ),
            ),
          const SizedBox(height: InkSpace.s6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _fasting,
            onChanged: (v) => setState(() => _fasting = v),
            title: Text('صيام متقطع', style: t.bodyStrong),
            subtitle: Text(
              'يظهر عدد الساعات وملاحظاته في ملف الخطة.',
              style: t.caption.copyWith(color: c.inkMuted),
            ),
          ),
          if (_fasting) ...[
            const SizedBox(height: InkSpace.s2),
            InkStepper(
              label: 'ساعات الصيام',
              value: _fastingHours,
              unit: 'ساعة',
              min: 1,
              max: 24,
              onChanged: (v) => setState(() => _fastingHours = v),
            ),
            const SizedBox(height: InkSpace.s4),
            InkField(
              label: 'ملاحظات الصيام',
              controller: _fastingNotes,
              minLines: 2,
              maxLines: 3,
              hint: 'مثال: الأكل من 12 ظهرًا إلى 8 مساءً',
            ),
          ],
          const SizedBox(height: InkSpace.s6),
          InkField(
            label: 'ملاحظات عامة',
            controller: _notes,
            minLines: 2,
            maxLines: 6,
            helper: 'تظهر في صفحة الملاحظات من ملف الخطة.',
          ),
          const SizedBox(height: InkSpace.s6),
          if (_editDietitian || dietitianMissing)
            InkField(
              label: 'اسم الأخصائي',
              controller: _dietitian,
              required: true,
              helper: 'يظهر على غلاف الملف. يُحفظ افتراضيًا من الإعدادات.',
              onChanged: (_) => setState(() {}),
            )
          else
            Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: 'الأخصائي: ',
                      style: t.body.copyWith(color: c.inkMuted),
                      children: [
                        TextSpan(text: _dietitian.text, style: t.bodyStrong),
                      ],
                    ),
                  ),
                ),
                InkButton.ghost(
                  label: 'تغيير',
                  compact: true,
                  onPressed: () => setState(() => _editDietitian = true),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
