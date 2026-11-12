import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../models/helper_drink.dart';
import '../../models/ingredient.dart';
import '../../providers/drink_supplement_providers.dart';
import '../../ui/dialogs.dart';
import '../../ui/fields.dart';
import '../../ui/form_surfaces.dart';
import '../../widgets/ingredient_list_editor.dart';
import '../../widgets/steps_list_editor.dart';

/// Adds a helper drink to the bank, or edits one. Pass [existing] to edit.
///
/// A page rather than a sheet: ingredients and steps take a while to type.
/// The drink is saved before the page closes, so a failed save keeps
/// everything that was typed. Page pattern: Form (page).
class DrinkFormScreen extends ConsumerStatefulWidget {
  const DrinkFormScreen({super.key, this.existing});

  final HelperDrink? existing;

  @override
  ConsumerState<DrinkFormScreen> createState() => _DrinkFormScreenState();
}

class _DrinkFormScreenState extends ConsumerState<DrinkFormScreen> {
  final _form = AppFormController();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _timing = TextEditingController(
    text: widget.existing?.timing ?? '',
  );
  late List<Ingredient> _ingredients = widget.existing?.ingredients ?? [];
  late List<String> _steps = widget.existing?.steps ?? [];

  @override
  void dispose() {
    _form.dispose();
    _name.dispose();
    _timing.dispose();
    super.dispose();
  }

  Future<Object?> _save() async {
    final notifier = ref.read(helperDrinkListProvider.notifier);
    final timing = _timing.text.trim();
    final drink = HelperDrink(
      id: widget.existing?.id ?? const Uuid().v4(),
      name: _name.text.trim(),
      ingredients: _ingredients,
      steps: _steps,
      timing: timing.isEmpty ? null : timing,
    );
    final ok = await runWithFeedback(
      context,
      () => widget.existing != null
          ? notifier.updateDrink(drink)
          : notifier.create(drink),
    );
    return ok ? drink : null;
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return FormPage(
      title: editing ? 'تعديل المشروب' : 'مشروب جديد',
      subtitle: editing ? widget.existing!.name : null,
      submitLabel: editing ? 'حفظ المشروب' : 'إضافة المشروب',
      controller: _form,
      onSubmit: _save,
      children: [
        AppTextField(
          label: 'اسم المشروب',
          controller: _name,
          required: true,
          hint: 'مثال: ماء بالليمون والنعناع',
          textInputAction: TextInputAction.next,
        ),
        AppTextField(
          label: 'التوقيت',
          controller: _timing,
          hint: 'مثال: مرة يوميًا بعد الغداء بساعة',
          helper: 'يظهر مع المشروب في ملف الخطة.',
          textInputAction: TextInputAction.done,
        ),
        IngredientListEditor(
          initial: _ingredients,
          onChanged: (v) => _ingredients = v,
        ),
        StepsListEditor(initial: _steps, onChanged: (v) => _steps = v),
      ],
    );
  }
}
