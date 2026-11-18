import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:nutri_flow/core/models/food_list_item.dart';
import 'package:nutri_flow/core/models/helper_drink.dart';
import 'package:nutri_flow/core/models/ingredient.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/recipe.dart';
import 'package:nutri_flow/core/models/supplement.dart';
import 'package:nutri_flow/core/models/tip.dart';
import 'package:nutri_flow/data/providers/drink_supplement_providers.dart';
import 'package:nutri_flow/data/providers/food_list_providers.dart';
import 'package:nutri_flow/data/providers/recipe_providers.dart';
import 'package:nutri_flow/data/providers/tips_providers.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/list_editors.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:uuid/uuid.dart';

String? _v(TextEditingController c) =>
    c.text.trim().isEmpty ? null : c.text.trim();

/// Shared shell for every library form: validates, saves with feedback,
/// closes on success; an existing entry gets a delete action at the top.
class _LibForm extends StatefulWidget {
  const _LibForm({
    required this.title,
    required this.saveLabel,
    required this.save,
    required this.children,
    this.delete,
    this.deleteName,
    this.deleteNote,
  });

  final String title;
  final String saveLabel;
  final Future<void> Function() save;
  final Future<void> Function()? delete;
  final String? deleteName;

  /// What deleting does to the plans that use the entry, in the confirm.
  /// Each kind says its own truth: a recipe is copied into its plans,
  /// a drink or a list item leaves them. Null: it leaves the library only.
  final String? deleteNote;
  final List<Widget> children;

  @override
  State<_LibForm> createState() => _LibFormState();
}

class _LibFormState extends State<_LibForm> {
  final _form = GlobalKey<FormState>();

  /// A save or a delete is running; both actions wait for it, so an entry
  /// being deleted cannot be saved again (or the other way round).
  bool _busy = false;

  /// Validates and saves. Never throws: [runInk] says a failure.
  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    final l10n = AppLocalizations.of(context);
    final nav = Navigator.of(context);
    final ok = await runInk(
      context,
      widget.save,
      success: l10n.librarySaved,
      failure: l10n.failedSave,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) nav.pop();
  }

  /// Asks, then deletes. Never throws: [runInk] says a failure.
  Future<void> _delete() async {
    final delete = widget.delete;
    if (delete == null) return;
    final l10n = AppLocalizations.of(context);
    final name = widget.deleteName ?? '';
    final nav = Navigator.of(context);
    final ok = await confirmInk(
      context,
      title: l10n.libraryDeleteTitle(name),
      body: widget.deleteNote ?? l10n.libraryDeleteNote,
      confirmLabel: l10n.actionDelete,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final done = await runInk(
      context,
      delete,
      success: l10n.libraryDeleted(name),
      failure: l10n.failedDelete,
    );
    // Dismissed while deleting: the route on top is no longer this sheet.
    if (!mounted) return;
    setState(() => _busy = false);
    if (done) nav.pop();
  }

  void _onSave() => unawaited(_save());

  void _onDelete() => unawaited(_delete());

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: InkSheetScaffold(
        title: widget.title,
        trailing: widget.delete == null
            ? null
            : InkIconButton(
                icon: InkIcons.trash,
                tooltip: AppLocalizations.of(
                  context,
                ).libraryDeleteNamed(widget.deleteName ?? ''),
                color: context.ink.dangerText,
                onPressed: _busy ? null : _onDelete,
              ),
        primary: InkButton(
          label: widget.saveLabel,
          expand: true,
          busy: _busy,
          onPressed: _onSave,
        ),
        children: widget.children,
      ),
    );
  }
}

const _gap = SizedBox(height: InkSpace.s4);

Widget _heading(BuildContext context, String text) => Padding(
  padding: const EdgeInsetsDirectional.only(
    top: InkSpace.s4,
    bottom: InkSpace.s3,
  ),
  child: Text(text, style: context.type.section),
);

// ---------------------------------------------------------------- recipes

Future<void> showRecipeForm(BuildContext context, {Recipe? existing}) =>
    showInkSheet<void>(
      context,
      fullHeight: true,
      builder: (_) => _RecipeForm(existing: existing),
    );

class _RecipeForm extends ConsumerStatefulWidget {
  const _RecipeForm({this.existing});
  final Recipe? existing;
  @override
  ConsumerState<_RecipeForm> createState() => _RecipeFormState();
}

class _RecipeFormState extends ConsumerState<_RecipeForm> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _tip = TextEditingController(text: widget.existing?.tip ?? '');
  late final _tags = TextEditingController(
    text:
        widget.existing?.tags.join(
          AppLocalizations.of(context).listSeparator,
        ) ??
        '',
  );
  late MealType _type = widget.existing?.mealType ?? MealType.breakfast;
  late List<Ingredient> _ingredients = widget.existing?.ingredients ?? const [];
  late List<String> _steps = widget.existing?.steps ?? const [];
  Uint8List? _photo;
  late String? _imageUrl = widget.existing?.imageUrl;

  /// Set after the first save, so a failed image upload retries as an
  /// update rather than creating a second copy.
  Recipe? _saved;

  @override
  void dispose() {
    _name.dispose();
    _tip.dispose();
    _tags.dispose();
    super.dispose();
  }

  /// Picks a photo from the gallery. A refused permission or an
  /// unreadable file is said, not dropped: the button otherwise looks
  /// dead.
  Future<void> _pick() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 95,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (mounted) setState(() => _photo = bytes);
    } on Exception catch (e, s) {
      debugLog('recipe form: image pick failed: $e\n$s');
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.libraryPhotoFailed)));
    }
  }

  Future<void> _save() async {
    final n = ref.read(recipeListProvider.notifier);
    final base = _saved ?? widget.existing;
    final recipe = Recipe(
      id: base?.id ?? const Uuid().v4(),
      name: _name.text.trim(),
      mealType: _type,
      imageUrl: _imageUrl,
      ingredients: _ingredients,
      steps: _steps,
      tip: _v(_tip),
      tags: [
        // A Latin or an Arabic comma (U+060C).
        for (final t in _tags.text.split(
          RegExp('[,${String.fromCharCode(0x060C)}]'),
        ))
          if (t.trim().isNotEmpty) t.trim(),
      ],
    );
    var saved = base == null
        ? await n.createRecipe(recipe)
        : await n.updateRecipe(recipe);
    _saved = saved;
    if (_photo case final photo?) {
      final url = await n.uploadImage(recipeId: saved.id, bytes: photo);
      saved = await n.updateRecipe(saved.copyWith(imageUrl: url));
      _photo = null;
      _imageUrl = url;
    }
  }

  /// The picked photo, else the saved one. A saved photo that no longer
  /// loads shows a plain tile (it can still be changed or removed) instead
  /// of an error.
  Widget? _preview(BuildContext context) => switch ((_photo, _imageUrl)) {
    (final photo?, _) => Image.memory(photo, fit: BoxFit.cover),
    (null, final url?) => Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => ColoredBox(color: context.ink.sunken),
    ),
    (null, null) => null,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final e = widget.existing;
    return _LibForm(
      title: e == null ? l10n.libraryRecipeNew : l10n.libraryRecipeEdit,
      saveLabel: e == null ? l10n.libraryRecipeAdd : l10n.libraryRecipeSave,
      save: _save,
      deleteName: e?.name,
      // copy_recipe_into_plans keeps it in every plan that used it.
      deleteNote: l10n.libraryRecipeDeleteNote,
      delete: e == null
          ? null
          : () => ref.read(recipeListProvider.notifier).deleteRecipe(e.id),
      children: [
        InkField(
          label: l10n.libraryRecipeName,
          controller: _name,
          required: true,
          hint: l10n.libraryRecipeNameHint,
        ),
        _gap,
        Text(l10n.libraryMealType, style: t.captionStrong),
        const SizedBox(height: InkSpace.s2),
        Wrap(
          spacing: InkSpace.s2,
          runSpacing: InkSpace.s2,
          children: [
            for (final m in MealType.values)
              InkChip(
                label: m.label(l10n),
                selected: _type == m,
                onTap: () => setState(() => _type = m),
              ),
          ],
        ),
        _gap,
        Row(
          children: [
            if (_preview(context) case final preview?) ...[
              ClipRRect(
                borderRadius: InkSpace.innerRadius,
                child: SizedBox.square(dimension: 64, child: preview),
              ),
              const SizedBox(width: InkSpace.s3),
            ],
            InkButton.secondary(
              label: _photo != null || _imageUrl != null
                  ? l10n.libraryPhotoChange
                  : l10n.libraryPhotoAdd,
              icon: InkIcons.image,
              compact: true,
              onPressed: () => unawaited(_pick()),
            ),
            if (_photo != null || _imageUrl != null)
              InkButton.ghost(
                label: l10n.actionRemove,
                compact: true,
                onPressed: () => setState(() {
                  _photo = null;
                  _imageUrl = null;
                }),
              ),
          ],
        ),
        _heading(context, l10n.libraryIngredients),
        IngredientEditor(
          initial: _ingredients,
          onChanged: (v) => _ingredients = v,
        ),
        _heading(context, l10n.libraryMethod),
        StepsEditor(initial: _steps, onChanged: (v) => _steps = v),
        _gap,
        InkField(
          label: l10n.libraryRecipeTip,
          controller: _tip,
          minLines: 2,
          maxLines: 3,
          helper: l10n.libraryRecipeTipHelper,
        ),
        _gap,
        InkField(
          label: l10n.libraryTags,
          controller: _tags,
          hint: l10n.libraryTagsHint,
          helper: l10n.libraryTagsHelper,
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------- drinks

Future<void> showDrinkForm(BuildContext context, {HelperDrink? existing}) =>
    showInkSheet<void>(
      context,
      fullHeight: true,
      builder: (_) => _DrinkForm(existing: existing),
    );

class _DrinkForm extends ConsumerStatefulWidget {
  const _DrinkForm({this.existing});
  final HelperDrink? existing;
  @override
  ConsumerState<_DrinkForm> createState() => _DrinkFormState();
}

class _DrinkFormState extends ConsumerState<_DrinkForm> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _timing = TextEditingController(
    text: widget.existing?.timing ?? '',
  );
  late List<Ingredient> _ingredients = widget.existing?.ingredients ?? const [];
  late List<String> _steps = widget.existing?.steps ?? const [];

  @override
  void dispose() {
    _name.dispose();
    _timing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final e = widget.existing;
    final n = ref.read(helperDrinkListProvider.notifier);
    return _LibForm(
      title: e == null ? l10n.libraryDrinkNew : l10n.libraryDrinkEdit,
      saveLabel: e == null ? l10n.libraryDrinkAdd : l10n.libraryDrinkSave,
      deleteName: e?.name,
      // plan_drinks.drink_id is on delete cascade.
      deleteNote: l10n.libraryRemovedFromPlansNote,
      delete: e == null ? null : () => n.delete(e.id),
      save: () {
        final d = HelperDrink(
          id: e?.id ?? const Uuid().v4(),
          name: _name.text.trim(),
          timing: _v(_timing),
          ingredients: _ingredients,
          steps: _steps,
        );
        return e == null ? n.create(d) : n.updateDrink(d);
      },
      children: [
        InkField(
          label: l10n.libraryDrinkName,
          controller: _name,
          required: true,
          hint: l10n.libraryDrinkNameHint,
        ),
        _gap,
        InkField(
          label: l10n.libraryTiming,
          controller: _timing,
          hint: l10n.libraryTimingHint,
        ),
        _heading(context, l10n.libraryIngredients),
        IngredientEditor(
          initial: _ingredients,
          onChanged: (v) => _ingredients = v,
        ),
        _heading(context, l10n.libraryMethod),
        StepsEditor(initial: _steps, onChanged: (v) => _steps = v),
      ],
    );
  }
}

// ------------------------------------------------------------ supplements

Future<void> showSupplementForm(BuildContext context, {Supplement? existing}) =>
    showInkSheet<void>(
      context,
      builder: (_) => _SupplementForm(existing: existing),
    );

class _SupplementForm extends ConsumerStatefulWidget {
  const _SupplementForm({this.existing});
  final Supplement? existing;
  @override
  ConsumerState<_SupplementForm> createState() => _SupplementFormState();
}

class _SupplementFormState extends ConsumerState<_SupplementForm> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _dose = TextEditingController(
    text: widget.existing?.defaultDose ?? '',
  );
  late final _timing = TextEditingController(
    text: widget.existing?.defaultTiming ?? '',
  );
  late final _notes = TextEditingController(
    text: widget.existing?.defaultNotes ?? '',
  );

  @override
  void dispose() {
    for (final c in [_name, _dose, _timing, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final e = widget.existing;
    final n = ref.read(supplementListProvider.notifier);
    return _LibForm(
      title: e == null ? l10n.librarySupplementNew : l10n.librarySupplementEdit,
      saveLabel: e == null
          ? l10n.librarySupplementAdd
          : l10n.librarySupplementSave,
      deleteName: e?.name,
      // plan_supplements.supplement_id is on delete set null.
      deleteNote: l10n.librarySupplementDeleteNote,
      delete: e == null ? null : () => n.delete(e.id),
      save: () {
        final s = Supplement(
          id: e?.id ?? const Uuid().v4(),
          name: _name.text.trim(),
          defaultDose: _v(_dose),
          defaultTiming: _v(_timing),
          defaultNotes: _v(_notes),
        );
        return e == null ? n.create(s) : n.updateSupplement(s);
      },
      children: [
        InkField(
          label: l10n.librarySupplementName,
          controller: _name,
          required: true,
          hint: l10n.librarySupplementNameHint,
        ),
        _gap,
        InkField(
          label: l10n.libraryDefaultDose,
          controller: _dose,
          hint: l10n.libraryDefaultDoseHint,
        ),
        _gap,
        InkField(
          label: l10n.libraryDefaultTiming,
          controller: _timing,
          hint: l10n.libraryDefaultTimingHint,
        ),
        _gap,
        InkField(
          label: l10n.labelNotes,
          controller: _notes,
          minLines: 2,
          maxLines: 3,
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------- tips

Future<void> showTipForm(BuildContext context, {Tip? existing}) =>
    showInkSheet<void>(context, builder: (_) => _TipForm(existing: existing));

class _TipForm extends ConsumerStatefulWidget {
  const _TipForm({this.existing});
  final Tip? existing;
  @override
  ConsumerState<_TipForm> createState() => _TipFormState();
}

class _TipFormState extends ConsumerState<_TipForm> {
  late final _text = TextEditingController(text: widget.existing?.text ?? '');
  late TipCategory _category = widget.existing?.category ?? TipCategory.general;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final e = widget.existing;
    final n = ref.read(tipListProvider.notifier);
    return _LibForm(
      title: e == null ? l10n.libraryTipNew : l10n.libraryTipEdit,
      saveLabel: e == null ? l10n.libraryTipAdd : l10n.libraryTipSave,
      deleteName: e?.text,
      delete: e == null ? null : () => n.delete(e.id),
      save: () {
        final tip = Tip(
          id: e?.id ?? const Uuid().v4(),
          text: _text.text.trim(),
          category: _category,
        );
        return e == null ? n.create(tip) : n.updateTip(tip);
      },
      children: [
        InkField(
          label: l10n.libraryTipText,
          controller: _text,
          required: true,
          minLines: 3,
          maxLines: 6,
          hint: l10n.libraryTipTextHint,
        ),
        _gap,
        InkSegmented<TipCategory>(
          semanticLabel: l10n.libraryCategory,
          segments: [for (final c in TipCategory.values) (c, c.label(l10n))],
          selected: _category,
          onChanged: (v) => setState(() => _category = v),
        ),
      ],
    );
  }
}

// --------------------------------------------------------------- messages

Future<void> showMessageForm(
  BuildContext context, {
  MotivationalMessage? existing,
}) => showInkSheet<void>(
  context,
  builder: (_) => _MessageForm(existing: existing),
);

class _MessageForm extends ConsumerStatefulWidget {
  const _MessageForm({this.existing});
  final MotivationalMessage? existing;
  @override
  ConsumerState<_MessageForm> createState() => _MessageFormState();
}

class _MessageFormState extends ConsumerState<_MessageForm> {
  late final _text = TextEditingController(text: widget.existing?.text ?? '');

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final e = widget.existing;
    final n = ref.read(motivationalMessageListProvider.notifier);
    return _LibForm(
      title: e == null ? l10n.libraryMessageNew : l10n.libraryMessageEdit,
      saveLabel: e == null ? l10n.libraryMessageAdd : l10n.libraryMessageSave,
      deleteName: e?.text,
      delete: e == null ? null : () => n.delete(e.id),
      save: () {
        final m = MotivationalMessage(
          id: e?.id ?? const Uuid().v4(),
          text: _text.text.trim(),
        );
        return e == null ? n.create(m) : n.updateMessage(m);
      },
      children: [
        InkField(
          label: l10n.libraryMessageText,
          controller: _text,
          required: true,
          minLines: 2,
          maxLines: 4,
          helper: l10n.libraryMessageTextHelper,
        ),
      ],
    );
  }
}

// ------------------------------------------------------ allowed/forbidden

Future<void> showFoodListForm(
  BuildContext context, {
  FoodListItem? existing,
  FoodListType type = FoodListType.allowed,
}) => showInkSheet<void>(
  context,
  builder: (_) => _FoodListForm(existing: existing, type: type),
);

class _FoodListForm extends ConsumerStatefulWidget {
  const _FoodListForm({required this.type, this.existing});
  final FoodListItem? existing;
  final FoodListType type;
  @override
  ConsumerState<_FoodListForm> createState() => _FoodListFormState();
}

class _FoodListFormState extends ConsumerState<_FoodListForm> {
  late final _item = TextEditingController(text: widget.existing?.item ?? '');
  late final _category = TextEditingController(
    text: widget.existing?.category ?? '',
  );
  late FoodListType _type = widget.existing?.listType ?? widget.type;

  @override
  void dispose() {
    _item.dispose();
    _category.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final e = widget.existing;
    final t = context.type;
    final n = ref.read(foodListProvider.notifier);
    final categories = {
      for (final i
          in ref.watch(foodListProvider).valueOrNull ?? const <FoodListItem>[])
        if (i.listType == _type && i.category.trim().isNotEmpty) i.category,
    };
    return _LibForm(
      title: e == null ? l10n.libraryListItemNew : l10n.libraryListItemEdit,
      saveLabel: e == null ? l10n.libraryListItemAdd : l10n.libraryListItemSave,
      deleteName: e?.item,
      // plan_food_lists.food_list_id is on delete cascade.
      deleteNote: l10n.libraryRemovedFromPlansNote,
      delete: e == null ? null : () => n.delete(e.id),
      save: () {
        final i = FoodListItem(
          id: e?.id ?? const Uuid().v4(),
          listType: _type,
          category: _category.text.trim(),
          item: _item.text.trim(),
        );
        return e == null ? n.create(i) : n.updateItem(i);
      },
      children: [
        InkSegmented<FoodListType>(
          segments: [for (final x in FoodListType.values) (x, x.label(l10n))],
          selected: _type,
          onChanged: (v) => setState(() => _type = v),
        ),
        _gap,
        InkField(
          label: l10n.libraryListItemName,
          controller: _item,
          required: true,
          hint: l10n.libraryListItemNameHint,
        ),
        _gap,
        InkField(
          label: l10n.libraryCategory,
          controller: _category,
          required: true,
          hint: l10n.libraryCategoryHint,
          onChanged: (_) => setState(() {}),
        ),
        if (categories.isNotEmpty) ...[
          const SizedBox(height: InkSpace.s2),
          Text(
            l10n.libraryUsedCategories,

            style: t.caption.copyWith(color: context.ink.inkMuted),
          ),
          const SizedBox(height: InkSpace.s1),
          Wrap(
            spacing: InkSpace.s2,
            runSpacing: InkSpace.s2,
            children: [
              for (final c in categories)
                InkChip(
                  label: c,
                  selected: _category.text.trim() == c,
                  onTap: () => setState(() => _category.text = c),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
