import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../models/ingredient.dart';
import '../../models/meal_type.dart';
import '../../models/plan_meal.dart';
import '../../models/recipe.dart';
import '../../providers/plan_providers.dart';
import '../../providers/recipe_providers.dart';
import '../../theme/tokens.dart';
import '../../ui/arabic_text.dart';
import '../../ui/buttons.dart';
import '../../ui/dialogs.dart';
import '../../ui/fields.dart';
import '../../ui/form_surfaces.dart';
import '../../ui/page.dart';
import '../../ui/panel.dart';
import '../../ui/states.dart';
import '../../ui/ui_strings.dart';
import '../../widgets/ingredient_list_editor.dart';
import '../../widgets/steps_list_editor.dart';

/// Adds or edits one meal in a day: a recipe from the bank (optionally with
/// quantities adjusted for this patient), or a meal written by hand.
///
/// A page rather than a sheet: editing ingredients and steps takes longer
/// than a quick edit. The meal is saved before the page closes, so a failed
/// save keeps everything that was typed.
class MealEditorPage extends ConsumerStatefulWidget {
  const MealEditorPage({
    super.key,
    required this.planId,
    required this.planDayId,
    required this.dayNumber,
    required this.mealType,
    this.existing,
  });

  final String planId;
  final String planDayId;
  final int dayNumber;
  final MealType mealType;
  final PlanMeal? existing;

  @override
  ConsumerState<MealEditorPage> createState() => _MealEditorPageState();
}

class _MealEditorPageState extends ConsumerState<MealEditorPage> {
  final _form = AppFormController();
  late bool _fromBank =
      widget.existing == null || widget.existing!.recipeId != null;
  late String? _recipeId = widget.existing?.recipeId;
  late bool _adjust =
      widget.existing?.customIngredients != null ||
      widget.existing?.customSteps != null;
  late final _name = TextEditingController(
    text: widget.existing?.customName ?? '',
  );
  late List<Ingredient> _ingredients = widget.existing?.customIngredients ?? [];
  late List<String> _steps = widget.existing?.customSteps ?? [];
  late MealType _type =
      MealType.planMealTypes.contains(widget.existing?.mealType)
      ? widget.existing!.mealType
      : widget.mealType;
  Uint8List? _pickedImage;
  late String? _imageUrl = widget.existing?.customImageUrl;
  bool _alsoSaveToBank = false;

  // Editor widgets are rebuilt with a new key when a recipe's defaults are
  // copied in, so they show the copied rows.
  int _editorsVersion = 0;

  @override
  void dispose() {
    _form.dispose();
    _name.dispose();
    super.dispose();
  }

  void _applyRecipeDefaults(Recipe recipe) {
    if (_ingredients.isEmpty) _ingredients = recipe.ingredients;
    if (_steps.isEmpty) _steps = recipe.steps;
    _editorsVersion++;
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
    final recipes = ref.read(recipeListProvider.notifier);
    final ok = await runWithFeedback(context, () async {
      var imageUrl = _imageUrl;
      if (!_fromBank && _pickedImage != null) {
        // Shares the recipe-images bucket under its own key: the photo
        // belongs to this plan's meal, not to a bank recipe.
        imageUrl = await recipes.uploadImage(
          recipeId: const Uuid().v4(),
          bytes: _pickedImage!,
        );
      }
      final meal = PlanMeal(
        id: widget.existing?.id ?? 'new-${const Uuid().v4()}',
        planDayId: widget.planDayId,
        mealType: _type,
        recipeId: _fromBank ? _recipeId : null,
        customName: _fromBank ? null : _name.text.trim(),
        customIngredients: _fromBank && !_adjust ? null : _ingredients,
        customSteps: _fromBank && !_adjust ? null : _steps,
        customImageUrl: _fromBank ? null : imageUrl,
        sortOrder: widget.existing?.sortOrder ?? 0,
      );
      await ref.read(planDetailProvider(widget.planId).notifier).saveMeal(meal);
      if (!_fromBank && _alsoSaveToBank) {
        // A separate copy: editing it in the bank later does not change this
        // plan.
        await recipes.createRecipe(
          Recipe(
            id: const Uuid().v4(),
            name: _name.text.trim(),
            mealType: _type,
            imageUrl: imageUrl,
            ingredients: _ingredients,
            steps: _steps,
          ),
        );
      }
    });
    return ok ? true : null;
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return FormPage(
      title: editing ? 'تعديل وجبة' : 'إضافة وجبة',
      subtitle: '${_type.labelAr} · اليوم ${widget.dayNumber}',
      submitLabel: editing ? 'حفظ الوجبة' : 'إضافة الوجبة',
      controller: _form,
      onSubmit: _save,
      children: [
        AppSegmented<bool>(
          expand: true,
          segments: const [(true, 'من البنك'), (false, 'إدخال يدوي')],
          selected: _fromBank,
          onChanged: (v) {
            _form.markDirty();
            setState(() => _fromBank = v);
          },
        ),
        if (_fromBank) ..._bankFields(context) else ..._manualFields(context),
      ],
    );
  }

  List<Widget> _bankFields(BuildContext context) {
    final recipes = ref.watch(recipeListProvider);
    return [
      _RecipeChoice(
        value: recipes,
        slot: _type,
        selectedId: _recipeId,
        onRetry: () => ref.invalidate(recipeListProvider),
        onSelected: (recipe) {
          _form.markDirty();
          setState(() {
            _recipeId = recipe.id;
            if (_adjust) _applyRecipeDefaults(recipe);
          });
        },
      ),
      if (_recipeId != null) ...[
        Panel(
          children: [
            SwitchRow(
              label: 'تعديل الكمية لهذه الحالة',
              subtitle: 'تبقى الوصفة الأصلية في البنك كما هي.',
              value: _adjust,
              onChanged: (v) {
                _form.markDirty();
                setState(() {
                  _adjust = v;
                  final recipe = recipes.valueOrNull
                      ?.where((r) => r.id == _recipeId)
                      .firstOrNull;
                  if (v && recipe != null) _applyRecipeDefaults(recipe);
                });
              },
            ),
          ],
        ),
        if (_adjust) ..._listEditors(),
      ],
    ];
  }

  List<Widget> _manualFields(BuildContext context) => [
    AppTextField(
      label: 'اسم الوجبة',
      controller: _name,
      required: true,
      hint: 'مثال: شوفان بالحليب والموز',
      textInputAction: TextInputAction.next,
    ),
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('الفترة', required: true),
        ChoiceChipRow<MealType>(
          options: [for (final t in MealType.planMealTypes) (t, t.labelAr)],
          selected: _type,
          onChanged: (t) {
            _form.markDirty();
            setState(() => _type = t);
          },
        ),
      ],
    ),
    _MealPhoto(
      bytes: _pickedImage,
      url: _imageUrl,
      onPick: _pickImage,
      onClear: () {
        _form.markDirty();
        setState(() {
          _pickedImage = null;
          _imageUrl = null;
        });
      },
    ),
    ..._listEditors(),
    Panel(
      children: [
        CheckRow(
          label: 'حفظ نسخة في بنك الوصفات أيضًا',
          subtitle:
              'لاستخدامها في خطط أخرى. تعديلها في البنك لاحقًا لا يغيّر هذه الخطة.',
          value: _alsoSaveToBank,
          onChanged: (v) => setState(() => _alsoSaveToBank = v),
        ),
      ],
    ),
  ];

  List<Widget> _listEditors() => [
    IngredientListEditor(
      key: ValueKey('ingredients-$_editorsVersion'),
      initial: _ingredients,
      onChanged: (v) => _ingredients = v,
    ),
    StepsListEditor(
      key: ValueKey('steps-$_editorsVersion'),
      initial: _steps,
      onChanged: (v) => _steps = v,
    ),
  ];
}

/// The recipe list with search, as a required single choice. Recipes for
/// the slot being filled come first.
class _RecipeChoice extends StatefulWidget {
  const _RecipeChoice({
    required this.value,
    required this.slot,
    required this.selectedId,
    required this.onSelected,
    required this.onRetry,
  });

  final AsyncValue<List<Recipe>> value;
  final MealType slot;
  final String? selectedId;
  final ValueChanged<Recipe> onSelected;
  final VoidCallback onRetry;

  @override
  State<_RecipeChoice> createState() => _RecipeChoiceState();
}

class _RecipeChoiceState extends State<_RecipeChoice>
    implements AppFieldHandle {
  final _search = TextEditingController();
  AppFormController? _form;
  bool _showError = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final form = AppFormScope.maybeOf(context);
    if (form != _form) {
      _form?.unregister(this);
      _form = form?..register(this);
    }
  }

  @override
  void didUpdateWidget(_RecipeChoice old) {
    super.didUpdateWidget(old);
    if (widget.selectedId != null && _showError) _showError = false;
  }

  @override
  void dispose() {
    _form?.unregister(this);
    _search.dispose();
    super.dispose();
  }

  @override
  bool validateNow() {
    final ok = widget.selectedId != null;
    if (mounted) setState(() => _showError = !ok);
    return ok;
  }

  @override
  void focusAndReveal() => Scrollable.ensureVisible(context, alignment: 0.1);

  @override
  double? get top {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached) return null;
    return box.localToGlobal(Offset.zero).dy;
  }

  List<Recipe> _visible(List<Recipe> all) {
    final q = _search.text.trim();
    final matches = q.isEmpty
        ? all
        : all.where((r) => ArabicText.matches(r.name, q)).toList();
    // Stable order: this slot's recipes first, each group by name.
    int byName(Recipe a, Recipe b) => a.name.compareTo(b.name);
    return [
      ...matches.where((r) => r.mealType == widget.slot).toList()..sort(byName),
      ...matches.where((r) => r.mealType != widget.slot).toList()..sort(byName),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: m.s2,
      children: [
        const FieldLabel('الوصفة', required: true),
        SearchField(
          controller: _search,
          semanticLabel: 'بحث في الوصفات',
          hint: 'ابحث في الوصفات',
          onChanged: (_) => setState(() {}),
        ),
        if (_showError)
          Semantics(
            liveRegion: true,
            child: Row(
              children: [
                Icon(Icons.error_outline, size: m.iconSmall, color: p.danger),
                SizedBox(width: m.s1),
                Expanded(
                  child: Text(
                    'اختر وصفة من القائمة، أو انتقل إلى «إدخال يدوي».',
                    style: context.text.bodySmall?.copyWith(color: p.danger),
                  ),
                ),
              ],
            ),
          ),
        widget.value.when(
          skipLoadingOnRefresh: true,
          loading: () => const DelayedReveal(
            child: Panel(children: [SkeletonRows(count: 4)]),
          ),
          error: (e, _) => Panel(
            children: [ErrorMessage(error: e, onRetry: widget.onRetry)],
          ),
          data: (all) {
            if (all.isEmpty) {
              return const Panel(
                children: [
                  StateMessage(
                    title: 'بنك الوصفات فارغ',
                    body:
                        'اكتب الوجبة في «إدخال يدوي» واحفظ نسخة منها في البنك لتعيد استخدامها.',
                  ),
                ],
              );
            }
            final shown = _visible(all);
            if (shown.isEmpty) {
              return Panel(
                children: [
                  StateMessage(
                    icon: Icons.search_off,
                    title: UiStrings.noResultsFor(_search.text.trim()),
                    body: UiStrings.noResultsBody,
                    action: AppButton.secondary(
                      label: UiStrings.clearSearch,
                      onPressed: () => setState(_search.clear),
                    ),
                  ),
                ],
              );
            }
            return RadioGroup<String>(
              groupValue: widget.selectedId,
              onChanged: (id) {
                final recipe = all.where((r) => r.id == id).firstOrNull;
                if (recipe != null) widget.onSelected(recipe);
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (title, group) in [
                    (
                      'وصفات ${widget.slot.labelAr}',
                      shown.where((r) => r.mealType == widget.slot).toList(),
                    ),
                    (
                      'وصفات أخرى',
                      shown.where((r) => r.mealType != widget.slot).toList(),
                    ),
                  ])
                    if (group.isNotEmpty) ...[
                      SectionHeader(title: title, top: m.s3),
                      Panel(
                        children: [
                          for (final r in group)
                            RadioRow<String>(
                              value: r.id,
                              label: r.name,
                              subtitle: r.mealType == widget.slot
                                  ? null
                                  : r.mealType.labelAr,
                            ),
                        ],
                      ),
                    ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// An optional photo for a hand-written meal.
class _MealPhoto extends StatelessWidget {
  const _MealPhoto({
    required this.bytes,
    required this.url,
    required this.onPick,
    required this.onClear,
  });

  final Uint8List? bytes;
  final String? url;
  final VoidCallback onPick;
  final VoidCallback onClear;

  bool get _has => bytes != null || (url != null && url!.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('صورة الوجبة', optional: true),
        Row(
          children: [
            ClipRRect(
              borderRadius: m.controlRadius,
              child: SizedBox.square(
                dimension: m.thumb + m.s6,
                child: bytes != null
                    ? Image.memory(bytes!, fit: BoxFit.cover)
                    : ImageThumb(
                        url: url,
                        placeholderIcon: Icons.image_outlined,
                      ),
              ),
            ),
            SizedBox(width: m.s3),
            Expanded(
              child: Wrap(
                spacing: m.s2,
                runSpacing: m.s2,
                children: [
                  AppButton.secondary(
                    label: _has ? 'تغيير الصورة' : 'اختيار صورة',
                    onPressed: onPick,
                  ),
                  if (_has)
                    AppButton.ghost(label: 'إزالة الصورة', onPressed: onClear),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
