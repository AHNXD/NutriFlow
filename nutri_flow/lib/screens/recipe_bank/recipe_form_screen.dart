import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../models/ingredient.dart';
import '../../models/meal_type.dart';
import '../../models/recipe.dart';
import '../../providers/recipe_providers.dart';
import '../../theme/tokens.dart';
import '../../ui/buttons.dart';
import '../../ui/dialogs.dart';
import '../../ui/fields.dart';
import '../../ui/form_surfaces.dart';
import '../../ui/panel.dart';
import '../../widgets/ingredient_list_editor.dart';
import '../../widgets/steps_list_editor.dart';

/// Adds a recipe to the bank, or edits one. Pass [existing] to edit.
///
/// A page rather than a sheet: ingredients and steps take a while to type.
/// The recipe is saved before the page closes, so a failed save keeps
/// everything that was typed. Page pattern: Form (page).
class RecipeFormScreen extends ConsumerStatefulWidget {
  const RecipeFormScreen({super.key, this.existing});

  final Recipe? existing;

  @override
  ConsumerState<RecipeFormScreen> createState() => _RecipeFormScreenState();
}

class _RecipeFormScreenState extends ConsumerState<RecipeFormScreen> {
  final _form = AppFormController();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _tip = TextEditingController(text: widget.existing?.tip ?? '');
  late final _tags = TextEditingController(
    text: widget.existing?.tags.join('، ') ?? '',
  );
  late MealType _mealType = widget.existing?.mealType ?? MealType.breakfast;
  late List<Ingredient> _ingredients = widget.existing?.ingredients ?? [];
  late List<String> _steps = widget.existing?.steps ?? [];
  Uint8List? _pickedImage;

  /// The stored row once a first save has written it — so saving again
  /// after a failed image upload updates that row instead of adding a copy.
  late Recipe? _saved = widget.existing;

  @override
  void dispose() {
    _form.dispose();
    _name.dispose();
    _tip.dispose();
    _tags.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 95,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    _form.markDirty();
    setState(() => _pickedImage = bytes);
  }

  Future<Object?> _save() async {
    final notifier = ref.read(recipeListProvider.notifier);
    Recipe? result;
    final ok = await runWithFeedback(context, () async {
      final tip = _tip.text.trim();
      final recipe = Recipe(
        id: _saved?.id ?? const Uuid().v4(),
        name: _name.text.trim(),
        mealType: _mealType,
        imageUrl: _saved?.imageUrl,
        ingredients: _ingredients,
        steps: _steps,
        tip: tip.isEmpty ? null : tip,
        tags: [
          for (final t in _tags.text.split(RegExp(r'[،,]')))
            if (t.trim().isNotEmpty) t.trim(),
        ],
      );
      var saved = _saved != null
          ? await notifier.updateRecipe(recipe)
          : await notifier.createRecipe(recipe);
      _saved = saved;
      if (_pickedImage != null) {
        final url = await notifier.uploadImage(
          recipeId: saved.id,
          bytes: _pickedImage!,
        );
        saved = await notifier.updateRecipe(saved.copyWith(imageUrl: url));
        _saved = saved;
      }
      result = saved;
    });
    return ok ? result : null;
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return FormPage(
      title: editing ? 'تعديل الوصفة' : 'وصفة جديدة',
      subtitle: editing ? widget.existing!.name : null,
      submitLabel: editing ? 'حفظ الوصفة' : 'إضافة الوصفة',
      controller: _form,
      onSubmit: _save,
      children: [
        AppTextField(
          label: 'اسم الوصفة',
          controller: _name,
          required: true,
          hint: 'مثال: شوفان بالحليب والموز',
          textInputAction: TextInputAction.next,
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FieldLabel('نوع الوجبة', required: true),
            ChoiceChipRow<MealType>(
              options: [for (final t in MealType.values) (t, t.labelAr)],
              selected: _mealType,
              onChanged: (t) {
                _form.markDirty();
                setState(() => _mealType = t);
              },
            ),
          ],
        ),
        _RecipePhoto(
          bytes: _pickedImage,
          url: widget.existing?.imageUrl,
          onPick: _pickImage,
        ),
        IngredientListEditor(
          initial: _ingredients,
          onChanged: (v) => _ingredients = v,
        ),
        StepsListEditor(initial: _steps, onChanged: (v) => _steps = v),
        AppTextField(
          label: 'نصيحة الوصفة',
          controller: _tip,
          minLines: 2,
          maxLines: 4,
          keyboardType: TextInputType.multiline,
          hint: 'مثال: يُنقع الشوفان من الليل ليسهل هضمه',
          helper: 'تظهر تحت الوجبة في ملف الخطة.',
        ),
        AppTextField(
          label: 'الوسوم',
          controller: _tags,
          hint: 'مثال: عالي البروتين، نباتي',
          helper: 'افصل بين الوسوم بفاصلة. يُبحث بها في بنك الوصفات.',
          textInputAction: TextInputAction.done,
        ),
      ],
    );
  }
}

/// The recipe's optional photo. The tile itself opens the picker, and so
/// does the button beside it.
class _RecipePhoto extends StatelessWidget {
  const _RecipePhoto({
    required this.bytes,
    required this.url,
    required this.onPick,
  });

  final Uint8List? bytes;
  final String? url;
  final VoidCallback onPick;

  bool get _has => bytes != null || (url != null && url!.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final label = _has ? 'تغيير الصورة' : 'اختيار صورة';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('صورة الوصفة', optional: true),
        Row(
          children: [
            Semantics(
              button: true,
              label: label,
              excludeSemantics: true,
              child: ClipRRect(
                borderRadius: m.controlRadius,
                child: SizedBox.square(
                  dimension: m.thumb + m.s6,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (bytes != null)
                        Image.memory(bytes!, fit: BoxFit.cover)
                      else
                        ImageThumb(
                          url: url,
                          placeholderIcon: Icons.add_photo_alternate_outlined,
                        ),
                      Material(
                        type: MaterialType.transparency,
                        child: InkWell(onTap: onPick),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(width: m.s3),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppButton.secondary(label: label, onPressed: onPick),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
