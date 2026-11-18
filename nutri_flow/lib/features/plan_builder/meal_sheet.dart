import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:nutri_flow/core/models/ingredient.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/plan_meal.dart';
import 'package:nutri_flow/core/models/recipe.dart';
import 'package:nutri_flow/core/text/fold.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/data/providers/recipe_providers.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/list_editors.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:uuid/uuid.dart';

/// Adds or edits a meal in one day. Returns true when saved.
Future<bool> showMealSheet(
  BuildContext context, {
  required String planId,
  required String planDayId,
  required int dayNumber,
  required MealType slot,
  String? dayMealId,
  PlanMeal? existing,
  int sortOrder = 0,
}) async {
  final saved = await showInkSheet<bool>(
    context,
    fullHeight: true,
    builder: (_) => _MealSheet(
      planId: planId,
      planDayId: planDayId,
      dayNumber: dayNumber,
      slot: slot,
      dayMealId: dayMealId,
      existing: existing,
      sortOrder: sortOrder,
    ),
  );
  return saved ?? false;
}

/// Why the sheet cannot save (or pick a photo), said above the form.
enum _MealError { photoAccess, noRecipe, noName }

class _MealSheet extends ConsumerStatefulWidget {
  const _MealSheet({
    required this.planId,
    required this.planDayId,
    required this.dayNumber,
    required this.slot,
    required this.existing,
    required this.sortOrder,
    this.dayMealId,
  });

  /// The block it was opened from; kept while the type is unchanged.
  final String? dayMealId;

  final String planId;
  final String planDayId;
  final int dayNumber;
  final MealType slot;
  final PlanMeal? existing;
  final int sortOrder;

  @override
  ConsumerState<_MealSheet> createState() => _MealSheetState();
}

class _MealSheetState extends ConsumerState<_MealSheet> {
  late bool _fromBank =
      widget.existing == null || widget.existing!.recipeId != null;
  late MealType _slot = widget.existing?.mealType ?? widget.slot;
  late String? _recipeId = widget.existing?.recipeId;
  late bool _adjust =
      widget.existing?.customIngredients != null &&
      widget.existing?.recipeId != null;
  late final _name = TextEditingController(
    text: widget.existing?.customName ?? '',
  );
  final _search = TextEditingController();
  late List<Ingredient> _ingredients =
      widget.existing?.customIngredients ?? const [];
  late List<String> _steps = widget.existing?.customSteps ?? const [];
  int _editorsVersion = 0;
  Uint8List? _photo;
  late String? _imageUrl = widget.existing?.customImageUrl;
  bool _saveCopy = false;
  bool _busy = false;

  /// The meal as saved by an earlier tap whose bank copy then failed: a
  /// retry updates it instead of adding the meal a second time.
  PlanMeal? _saved;
  String? _uploadedUrl;
  _MealError? _error;

  @override
  void dispose() {
    _name.dispose();
    _search.dispose();
    super.dispose();
  }

  void _pickRecipe(Recipe r) => setState(() {
    _recipeId = r.id;
    _error = null;
    // Adjusting starts from the recipe's own quantities.
    if (_adjust || _ingredients.isEmpty) {
      _ingredients = r.ingredients;
      _steps = r.steps;
      _editorsVersion++;
    }
  });

  Future<void> _pickPhoto() async {
    final Uint8List bytes;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 95,
      );
      if (picked == null) return;
      bytes = await picked.readAsBytes();
    } on Exception catch (e, s) {
      // Typically photo access denied: say so instead of doing nothing.
      debugLog('meal sheet: pick photo failed: $e\n$s');
      if (!mounted) return;
      setState(() => _error = _MealError.photoAccess);
      return;
    }
    if (!mounted) return;
    setState(() {
      _photo = bytes;
      _uploadedUrl = null;
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_fromBank && _recipeId == null) {
      setState(() => _error = _MealError.noRecipe);
      return;
    }
    if (!_fromBank && _name.text.trim().isEmpty) {
      setState(() => _error = _MealError.noName);
      return;
    }
    setState(() => _busy = true);
    final l10n = AppLocalizations.of(context);
    final recipes = ref.read(recipeListProvider.notifier);
    final ok = await runInk(context, () async {
      var imageUrl = _imageUrl;
      if (!_fromBank && _photo != null) {
        imageUrl = _uploadedUrl ??= await recipes.uploadImage(
          recipeId: const Uuid().v4(),
          bytes: _photo!,
        );
      }
      _saved = await ref
          .read(planDetailProvider(widget.planId).notifier)
          .saveMeal(
            PlanMeal(
              id:
                  _saved?.id ??
                  widget.existing?.id ??
                  'new-${const Uuid().v4()}',
              planDayId: widget.planDayId,
              mealType: _slot,
              recipeId: _fromBank ? _recipeId : null,
              customName: _fromBank ? null : _name.text.trim(),
              customIngredients: _fromBank && !_adjust ? null : _ingredients,
              customSteps: _fromBank && !_adjust ? null : _steps,
              customImageUrl: _fromBank ? null : imageUrl,
              sortOrder: widget.existing?.sortOrder ?? widget.sortOrder,
              dayMealId: _slot == widget.slot ? widget.dayMealId : null,
            ),
          );
      if (!_fromBank && _saveCopy) {
        await recipes.createRecipe(
          Recipe(
            id: const Uuid().v4(),
            name: _name.text.trim(),
            mealType: _slot,
            imageUrl: imageUrl,
            ingredients: _ingredients,
            steps: _steps,
          ),
        );
      }
    }, failure: l10n.planBuilderMealSaveFailed);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    // Busy disables the trash and save buttons: a second tap would send a
    // second delete, and its pop would close the plan under the sheet.
    if (_busy) return;
    setState(() => _busy = true);
    final existing = widget.existing!;
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(planDetailProvider(widget.planId).notifier);
    final ok = await runInk(
      context,
      () => notifier.deleteMeal(existing.planDayId, existing.id),
      success: l10n.planBuilderMealDeleted,
      failure: l10n.failedDelete,
      onUndo: () => notifier.saveMeal(
        PlanMeal(
          id: 'new-${existing.id}',
          planDayId: existing.planDayId,
          mealType: existing.mealType,
          recipeId: existing.recipeId,
          customName: existing.customName,
          customIngredients: existing.customIngredients,
          customSteps: existing.customSteps,
          customImageUrl: existing.customImageUrl,
          sortOrder: existing.sortOrder,
          // Back into the same block (the 2nd snack, not the 1st).
          dayMealId: existing.dayMealId,
        ),
      ),
    );
    // A sheet closed during the request is gone: popping now would close
    // the screen under it.
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final editing = widget.existing != null;
    return InkSheetScaffold(
      title: editing
          ? l10n.planBuilderEditMeal
          : l10n.planBuilderAddMealOf(_slot.label(l10n)),
      subtitle: l10n.planBuilderDayN(widget.dayNumber),
      trailing: editing
          ? InkIconButton(
              icon: InkIcons.trash,
              tooltip: l10n.planBuilderDeleteMeal,
              color: c.dangerText,
              onPressed: _busy ? null : () => launchInk(context, _delete),
            )
          : null,
      primary: InkButton(
        label: editing ? l10n.planBuilderSaveMeal : l10n.planBuilderAddMeal,
        expand: true,
        busy: _busy,
        onPressed: _fromBank && _recipeId == null
            ? null
            : () => launchInk(context, _save),
      ),
      children: [
        InkSegmented<bool>(
          semanticLabel: l10n.planBuilderMealSource,
          segments: [
            (true, l10n.planBuilderFromRecipeBank),
            (false, l10n.planBuilderManual),
          ],
          selected: _fromBank,
          onChanged: (v) => setState(() {
            _fromBank = v;
            _error = null;
          }),
        ),
        const SizedBox(height: InkSpace.s5),
        Text(l10n.planBuilderMealTime, style: t.captionStrong),
        const SizedBox(height: InkSpace.s2),
        InkSegmented<MealType>(
          semanticLabel: l10n.planBuilderMealTime,
          segments: [
            for (final type in MealType.planMealTypes) (type, type.label(l10n)),
          ],
          selected: _slot,
          onChanged: (v) => setState(() => _slot = v),
        ),
        const SizedBox(height: InkSpace.s5),
        if (_error != null) ...[
          Semantics(
            liveRegion: true,
            child: Text(switch (_error!) {
              _MealError.photoAccess => l10n.planBuilderPhotoPickFailed,
              _MealError.noRecipe => l10n.planBuilderPickRecipeError,
              _MealError.noName => l10n.planBuilderMealNameRequired,
            }, style: t.bodyStrong.copyWith(color: c.dangerText)),
          ),
          const SizedBox(height: InkSpace.s3),
        ],
        if (_fromBank) ..._bank(context) else ..._manual(context),
      ],
    );
  }

  List<Widget> _bank(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final recipes = ref.watch(recipeListProvider);
    return [
      InkSearchField(
        controller: _search,
        hint: l10n.planBuilderRecipeSearchHint,
        inSheet: true,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: InkSpace.s3),
      switch (recipes) {
        AsyncData(:final value) => _RecipeList(
          recipes: value,
          query: _search.text,
          slot: _slot,
          selected: _recipeId,
          onPick: _pickRecipe,
        ),
        AsyncError(:final error) => InkErrorInline(
          title: l10n.planBuilderRecipesLoadFailed,
          error: error,
          onRetry: () => ref.invalidate(recipeListProvider),
        ),
        _ => const Column(
          children: [
            Skeleton(height: 56),
            SizedBox(height: InkSpace.s2),
            Skeleton(height: 56),
          ],
        ),
      },
      const SizedBox(height: InkSpace.s5),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: _adjust,
        onChanged: (v) => setState(() {
          _adjust = v;
          if (v && _ingredients.isEmpty && _recipeId != null) {
            final r = recipes.valueOrNull
                ?.where((x) => x.id == _recipeId)
                .firstOrNull;
            if (r != null) {
              _ingredients = r.ingredients;
              _steps = r.steps;
              _editorsVersion++;
            }
          }
        }),
        title: Text(l10n.planBuilderAdjustQuantities, style: t.bodyStrong),
        subtitle: Text(
          l10n.planBuilderAdjustQuantitiesHint,
          style: t.caption.copyWith(color: c.inkMuted),
        ),
      ),
      if (_adjust) ...[
        const SizedBox(height: InkSpace.s3),
        ..._editors(context),
      ],
    ];
  }

  List<Widget> _manual(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    return [
      InkField(
        label: l10n.planBuilderMealName,
        controller: _name,
        required: true,
        hint: l10n.planBuilderMealNameHint,
      ),
      const SizedBox(height: InkSpace.s5),
      ..._editors(context),
      const SizedBox(height: InkSpace.s5),
      Text(l10n.planBuilderMealPhoto, style: t.captionStrong),
      const SizedBox(height: InkSpace.s2),
      Row(
        children: [
          if (_photo != null || _imageUrl != null) ...[
            ClipRRect(
              borderRadius: InkSpace.innerRadius,
              child: SizedBox.square(
                dimension: 64,
                child: _photo != null
                    ? Image.memory(_photo!, fit: BoxFit.cover)
                    : Image.network(_imageUrl!, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(width: InkSpace.s3),
          ],
          InkButton.secondary(
            label: _photo != null || _imageUrl != null
                ? l10n.planBuilderChangePhoto
                : l10n.planBuilderChoosePhoto,
            icon: InkIcons.image,
            compact: true,
            onPressed: () => launchInk(context, _pickPhoto),
          ),
          if (_photo != null || _imageUrl != null)
            InkButton.ghost(
              label: l10n.actionRemove,
              compact: true,
              onPressed: () => setState(() {
                _photo = null;
                _uploadedUrl = null;
                _imageUrl = null;
              }),
            ),
        ],
      ),
      const SizedBox(height: InkSpace.s4),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: _saveCopy,
        onChanged: (v) => setState(() => _saveCopy = v),
        title: Text(l10n.planBuilderSaveCopyToBank, style: t.bodyStrong),
        subtitle: Text(
          l10n.planBuilderSaveCopyHint,
          style: t.caption.copyWith(color: c.inkMuted),
        ),
      ),
    ];
  }

  List<Widget> _editors(BuildContext context) => [
    Text(
      AppLocalizations.of(context).planBuilderIngredients,
      style: context.type.section,
    ),
    const SizedBox(height: InkSpace.s3),
    IngredientEditor(
      key: ValueKey('ing$_editorsVersion'),
      initial: _ingredients,
      onChanged: (v) => _ingredients = v,
    ),
    const SizedBox(height: InkSpace.s5),
    Text(
      AppLocalizations.of(context).planBuilderMethod,
      style: context.type.section,
    ),
    const SizedBox(height: InkSpace.s3),
    StepsEditor(
      key: ValueKey('steps$_editorsVersion'),
      initial: _steps,
      onChanged: (v) => _steps = v,
    ),
  ];
}

/// Recipes as a single-choice list: the slot's own type first. Shows a
/// page at a time; the rest are a tap away, never silently cut off.
class _RecipeList extends StatefulWidget {
  const _RecipeList({
    required this.recipes,
    required this.query,
    required this.slot,
    required this.selected,
    required this.onPick,
  });

  final List<Recipe> recipes;
  final String query;
  final MealType slot;
  final String? selected;
  final ValueChanged<Recipe> onPick;

  @override
  State<_RecipeList> createState() => _RecipeListState();
}

class _RecipeListState extends State<_RecipeList> {
  static const _page = 40;
  int _limit = _page;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final recipes = widget.recipes;
    final query = widget.query;
    final slot = widget.slot;
    final selected = widget.selected;
    if (recipes.isEmpty) {
      return Text(
        l10n.planBuilderRecipeBankEmpty,
        style: t.body.copyWith(color: c.inkMuted),
      );
    }
    final matching = [
      for (final r in recipes)
        if (Fold.matches(r.name, query) ||
            r.tags.any((tag) => Fold.matches(tag, query)))
          r,
    ];
    // The slot's own first, each group in bank order (List.sort is not
    // stable, so the page cut would fall on an arbitrary recipe).
    final hits = [
      ...matching.where((r) => r.mealType == slot),
      ...matching.where((r) => r.mealType != slot),
    ];
    if (hits.isEmpty) {
      return Text(
        l10n.planBuilderNoRecipesMatch(query),
        style: t.body.copyWith(color: c.inkMuted),
      );
    }
    final own = hits.where((r) => r.mealType == slot).length;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.sunken,
        borderRadius: InkSpace.cardRadius,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, r) in hits.take(_limit).indexed) ...[
              if (i == 0 || i == own)
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    InkSpace.s4,
                    InkSpace.s3,
                    InkSpace.s4,
                    0,
                  ),
                  child: Text(
                    i < own
                        ? l10n.planBuilderRecipesOf(slot.label(l10n))
                        : l10n.planBuilderOtherRecipes,
                    style: t.captionStrong.copyWith(color: c.inkMuted),
                  ),
                ),
              Semantics(
                selected: r.id == selected,
                button: true,
                child: InkWell(
                  borderRadius: InkSpace.cardRadius,
                  onTap: () => widget.onPick(r),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: InkSpace.s4,
                      vertical: InkSpace.s3,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.name,
                                style: r.id == selected ? t.bodyStrong : t.body,
                              ),
                              Text(
                                [
                                  r.mealType.label(l10n),
                                  if (r.ingredients.isNotEmpty)
                                    ingredientSummary(r.ingredients, max: 3),
                                ].join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.caption.copyWith(color: c.inkMuted),
                              ),
                            ],
                          ),
                        ),
                        AnimatedOpacity(
                          opacity: r.id == selected ? 1 : 0,
                          duration: context.motionFor(context.motion.quick),
                          child: Container(
                            padding: const EdgeInsetsDirectional.all(4),
                            decoration: BoxDecoration(
                              color: c.primary,
                              shape: BoxShape.circle,
                            ),
                            child: InkIcon(
                              InkIcons.check,
                              size: 16,
                              color: c.onPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            if (hits.length > _limit)
              Padding(
                padding: const EdgeInsetsDirectional.all(InkSpace.s3),
                child: InkButton.secondary(
                  label: l10n.planBuilderShowMoreLeft(hits.length - _limit),
                  onPressed: () => setState(() => _limit += _page),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
