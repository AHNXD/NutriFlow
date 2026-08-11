import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../models/ingredient.dart';
import '../../models/meal_type.dart';
import '../../models/plan_meal.dart';
import '../../models/recipe.dart';
import '../../providers/recipe_providers.dart';
import '../../widgets/ingredient_list_editor.dart';
import '../../widgets/steps_list_editor.dart';

/// Bottom sheet to add/edit one `plan_meals` row: either a bank recipe
/// (optionally with per-patient quantity overrides) or a fully hand-written
/// meal — see schema.sql comment on `plan_meals` for why both can coexist.
Future<PlanMeal?> showMealEditorSheet(
  BuildContext context, {
  required String planDayId,
  required MealType mealType,
  PlanMeal? existing,
}) {
  return showModalBottomSheet<PlanMeal>(
    context: context,
    isScrollControlled: true,
    builder: (context) => DraggableScrollableSheet(
      initialChildSize: 0.9,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) => _MealEditorContent(
        planDayId: planDayId,
        mealType: mealType,
        existing: existing,
        scrollController: scrollController,
      ),
    ),
  );
}

class _MealEditorContent extends ConsumerStatefulWidget {
  const _MealEditorContent({
    required this.planDayId,
    required this.mealType,
    required this.existing,
    required this.scrollController,
  });

  final String planDayId;
  final MealType mealType;
  final PlanMeal? existing;
  final ScrollController scrollController;

  @override
  ConsumerState<_MealEditorContent> createState() => _MealEditorContentState();
}

class _MealEditorContentState extends ConsumerState<_MealEditorContent> {
  late bool _fromBank;
  String? _recipeId;
  bool _overrideQuantities = false;
  late final TextEditingController _nameCtrl;
  List<Ingredient> _ingredients = [];
  List<String> _steps = [];
  String _search = '';

  /// Slot the meal occupies. Seeded from the slot that was tapped, but
  /// editable — a hand-entered meal is not always for the slot it was
  /// started from.
  late MealType _mealType;

  /// Photo for a hand-entered meal: bytes while unsaved, URL once uploaded.
  Uint8List? _pickedImage;
  String? _imageUrl;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final m = widget.existing;
    _fromBank = m == null ? true : m.recipeId != null;
    _recipeId = m?.recipeId;
    _overrideQuantities =
        m?.customIngredients != null || m?.customSteps != null;
    _nameCtrl = TextEditingController(text: m?.customName ?? '');
    _ingredients = m?.customIngredients ?? [];
    _steps = m?.customSteps ?? [];
    _mealType = m?.mealType ?? widget.mealType;
    _imageUrl = m?.customImageUrl;
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 95,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (mounted) setState(() => _pickedImage = bytes);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _applyRecipeDefaults(Recipe recipe) {
    if (_ingredients.isEmpty) _ingredients = recipe.ingredients;
    if (_steps.isEmpty) _steps = recipe.steps;
  }

  Future<void> _submit() async {
    if (_fromBank && _recipeId == null) return;
    if (!_fromBank && _nameCtrl.text.trim().isEmpty) return;

    setState(() => _busy = true);
    try {
      var imageUrl = _imageUrl;
      if (!_fromBank && _pickedImage != null) {
        // Shares the recipe-images bucket; the key is a plain uuid because
        // this image belongs to a plan meal, not to a bank recipe.
        imageUrl = await ref
            .read(recipeListProvider.notifier)
            .uploadImage(recipeId: const Uuid().v4(), bytes: _pickedImage!);
      }

      if (!_fromBank && mounted) await _offerToSaveInBank(imageUrl);

      if (!mounted) return;
      Navigator.pop(
        context,
        PlanMeal(
          id:
              widget.existing?.id ??
              'new-${DateTime.now().microsecondsSinceEpoch}',
          planDayId: widget.planDayId,
          mealType: _mealType,
          recipeId: _fromBank ? _recipeId : null,
          customName: _fromBank ? null : _nameCtrl.text.trim(),
          customIngredients: (_fromBank && !_overrideQuantities)
              ? null
              : _ingredients,
          customSteps: (_fromBank && !_overrideQuantities) ? null : _steps,
          customImageUrl: _fromBank ? null : imageUrl,
          sortOrder: widget.existing?.sortOrder ?? 0,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('تعذّر الحفظ: $e')));
      }
    }
  }

  /// A meal typed out by hand is usually worth keeping. Offers to copy it
  /// into the bank — a *copy*, so the plan keeps its own snapshot and later
  /// edits to the bank recipe cannot rewrite a plan already sent out.
  Future<void> _offerToSaveInBank(String? imageUrl) async {
    final name = _nameCtrl.text.trim();
    final save = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حفظ في بنك الأكلات؟'),
        content: Text(
          'هل تريد إضافة "$name" إلى بنك الأكلات لاستخدامها في خطط أخرى؟\n\n'
          'ستُحفظ نسخة مستقلة — تعديلها لاحقًا في البنك لن يغيّر هذه الخطة.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('لا، شكرًا'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حفظ في البنك'),
          ),
        ],
      ),
    );
    if (save != true) return;

    await ref
        .read(recipeListProvider.notifier)
        .createRecipe(
          Recipe(
            id: const Uuid().v4(),
            name: name,
            mealType: _mealType,
            imageUrl: imageUrl,
            ingredients: _ingredients,
            steps: _steps,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final recipesAsync = ref.watch(recipeListProvider);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${widget.mealType.labelAr} — ${widget.existing == null ? 'إضافة' : 'تعديل'}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('من البنك')),
                ButtonSegment(value: false, label: Text('إدخال يدوي')),
              ],
              selected: {_fromBank},
              onSelectionChanged: (s) => setState(() => _fromBank = s.first),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              controller: widget.scrollController,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                if (_fromBank) ...[
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'بحث عن أكلة...',
                    ),
                    onChanged: (v) => setState(() => _search = v),
                  ),
                  const SizedBox(height: 8),
                  recipesAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (e, _) => Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('تعذّر تحميل بنك الأكلات: $e'),
                    ),
                    data: (recipes) {
                      final filtered = recipes
                          .where(
                            (r) =>
                                _search.trim().isEmpty ||
                                r.name.toLowerCase().contains(
                                  _search.trim().toLowerCase(),
                                ),
                          )
                          .toList();
                      if (filtered.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.all(24),
                          child: Text('لا توجد نتائج'),
                        );
                      }
                      return Column(
                        children: [
                          for (final recipe in filtered)
                            ListTile(
                              selected: _recipeId == recipe.id,
                              selectedTileColor: Colors.black.withValues(
                                alpha: 0.04,
                              ),
                              leading: Icon(
                                _recipeId == recipe.id
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                              ),
                              title: Text(recipe.name),
                              subtitle: Text(recipe.mealType.labelAr),
                              onTap: () => setState(() {
                                _recipeId = recipe.id;
                                _applyRecipeDefaults(recipe);
                              }),
                            ),
                        ],
                      );
                    },
                  ),
                  if (_recipeId != null) ...[
                    const Divider(height: 24),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _overrideQuantities,
                      title: const Text('تعديل الكمية لهذه الحالة'),
                      subtitle: const Text(
                        'بدون تغيير الوصفة الأصلية في البنك',
                      ),
                      onChanged: (v) {
                        setState(() {
                          _overrideQuantities = v;
                          if (v && _ingredients.isEmpty) {
                            final recipe = recipesAsync.valueOrNull?.firstWhere(
                              (r) => r.id == _recipeId,
                            );
                            if (recipe != null) _applyRecipeDefaults(recipe);
                          }
                        });
                      },
                    ),
                    if (_overrideQuantities) ...[
                      const SizedBox(height: 8),
                      IngredientListEditor(
                        initial: _ingredients,
                        onChanged: (v) => _ingredients = v,
                      ),
                      const SizedBox(height: 16),
                      StepsListEditor(
                        initial: _steps,
                        onChanged: (v) => _steps = v,
                      ),
                    ],
                  ],
                ] else ...[
                  TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(labelText: 'اسم الوجبة'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<MealType>(
                    initialValue: _mealType,
                    decoration: const InputDecoration(labelText: 'نوع الوجبة'),
                    items: [
                      for (final t in MealType.values)
                        DropdownMenuItem(value: t, child: Text(t.labelAr)),
                    ],
                    onChanged: (t) =>
                        setState(() => _mealType = t ?? _mealType),
                  ),
                  const SizedBox(height: 12),
                  _MealImageField(
                    bytes: _pickedImage,
                    url: _imageUrl,
                    onPick: _pickImage,
                    onClear: () => setState(() {
                      _pickedImage = null;
                      _imageUrl = null;
                    }),
                  ),
                  const SizedBox(height: 16),
                  IngredientListEditor(
                    initial: _ingredients,
                    onChanged: (v) => _ingredients = v,
                  ),
                  const SizedBox(height: 16),
                  StepsListEditor(
                    initial: _steps,
                    onChanged: (v) => _steps = v,
                  ),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('حفظ الوجبة'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Square thumbnail + pick/remove controls for a hand-entered meal's photo.
class _MealImageField extends StatelessWidget {
  const _MealImageField({
    required this.bytes,
    required this.url,
    required this.onPick,
    required this.onClear,
  });

  final Uint8List? bytes;
  final String? url;
  final VoidCallback onPick;
  final VoidCallback onClear;

  bool get _hasImage => bytes != null || (url != null && url!.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 76,
            height: 76,
            child: bytes != null
                ? Image.memory(bytes!, fit: BoxFit.cover)
                : (url != null && url!.isNotEmpty)
                ? Image.network(url!, fit: BoxFit.cover)
                : Container(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    child: const Icon(Icons.image_outlined, size: 26),
                  ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'صورة الوجبة (اختياري)',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: onPick,
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: Text(_hasImage ? 'تغيير' : 'اختيار صورة'),
                  ),
                  if (_hasImage)
                    TextButton(onPressed: onClear, child: const Text('إزالة')),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
