import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../models/plan.dart';
import '../../providers/dietitian_profile_providers.dart';
import '../../providers/plan_providers.dart';
import '../../ui/dialogs.dart';
import '../../ui/fields.dart';
import '../../ui/form_surfaces.dart';
import '../../ui/number_input.dart';

/// A new plan's facts. The days are created with the plan; the PDF's look
/// is chosen later, on the preview, where its effect can be seen.
/// Page pattern: Form (page).
class CreatePlanScreen extends ConsumerStatefulWidget {
  const CreatePlanScreen({super.key});

  @override
  ConsumerState<CreatePlanScreen> createState() => _CreatePlanScreenState();
}

class _CreatePlanScreenState extends ConsumerState<CreatePlanScreen> {
  final _patient = TextEditingController();
  final _dietitian = TextEditingController();
  final _days = TextEditingController(text: '7');
  final _fastingHours = TextEditingController();
  final _fastingNotes = TextEditingController();
  final _notes = TextEditingController();
  bool _prefilled = false;

  @override
  void dispose() {
    for (final c in [
      _patient,
      _dietitian,
      _days,
      _fastingHours,
      _fastingNotes,
      _notes,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _text(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<Object?> _create() async {
    Plan? created;
    final ok = await runWithFeedback(context, () async {
      created = await ref
          .read(planListProvider.notifier)
          .create(
            Plan(
              id: const Uuid().v4(),
              patientName: _patient.text.trim(),
              dietitianName: _dietitian.text.trim(),
              durationDays: NumberInput.parse(_days.text)?.round() ?? 7,
              fastingHours: NumberInput.parse(_fastingHours.text)?.round(),
              fastingNotes: _text(_fastingNotes),
              generalNotes: _text(_notes),
            ),
          );
    }, failure: 'تعذّر إنشاء الخطة.');
    return ok ? created : null;
  }

  @override
  Widget build(BuildContext context) {
    // The dietitian's name comes from the profile once, without
    // overwriting anything typed.
    final profile = ref.watch(dietitianProfileProvider).valueOrNull;
    if (!_prefilled && profile?.name != null && _dietitian.text.isEmpty) {
      _prefilled = true;
      _dietitian.text = profile!.name!;
    }

    return FormPage(
      title: 'خطة جديدة',
      subtitle: 'تُنشأ الأيام فارغة، ثم تُبنى من بنك الوصفات.',
      submitLabel: 'إنشاء الخطة',
      onSubmit: _create,
      children: [
        AppTextField(
          label: 'اسم المريض',
          controller: _patient,
          required: true,
          hint: 'مثال: سارة أحمد',
          textCapitalization: TextCapitalization.words,
          autofillHints: const [AutofillHints.name],
          textInputAction: TextInputAction.next,
        ),
        AppTextField(
          label: 'اسم الأخصائي',
          controller: _dietitian,
          required: true,
          helper: 'يظهر على غلاف الملف. يُملأ من الإعدادات.',
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
        ),
        NumberField(
          label: 'عدد الأيام',
          controller: _days,
          unit: 'يوم',
          required: true,
          min: 1,
          max: 31,
          decimals: 0,
          step: 1,
        ),
        NumberField(
          label: 'ساعات الصيام',
          controller: _fastingHours,
          unit: 'ساعة',
          min: 1,
          max: 24,
          decimals: 0,
          step: 1,
          hint: 'مثال: 16',
          helper: 'اتركه فارغًا إن لم تتضمن الخطة صيامًا متقطعًا.',
        ),
        AppTextField(
          label: 'ملاحظات الصيام',
          controller: _fastingNotes,
          minLines: 2,
          maxLines: 3,
          keyboardType: TextInputType.multiline,
          hint: 'مثال: الأكل من 12 ظهرًا إلى 8 مساءً',
        ),
        AppTextField(
          label: 'ملاحظات عامة',
          controller: _notes,
          minLines: 2,
          maxLines: 4,
          keyboardType: TextInputType.multiline,
          helper: 'تظهر في صفحة الملاحظات من ملف الخطة.',
        ),
      ],
    );
  }
}
