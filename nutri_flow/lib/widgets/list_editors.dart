import 'dart:async';

import 'package:flutter/material.dart';

import 'package:nutri_flow/core/models/ingredient.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/ink_l10n.dart';
import 'package:nutri_flow/widgets/sheets.dart';

/// Edits a list of ingredients: item, amount, unit per line. Each line can
/// carry a one-level preparation (sub-recipe), edited in its own sheet.
class IngredientEditor extends StatefulWidget {
  const IngredientEditor({
    required this.initial,
    required this.onChanged,
    super.key,
    this.allowSub = true,
  });

  final List<Ingredient> initial;
  final ValueChanged<List<Ingredient>> onChanged;
  final bool allowSub;

  @override
  State<IngredientEditor> createState() => _IngredientEditorState();
}

class _Line {
  _Line(Ingredient i)
    : item = TextEditingController(text: i.item),
      amount = TextEditingController(text: i.amount),
      unit = TextEditingController(text: i.unit),
      sub = i.sub;
  final TextEditingController item;
  final TextEditingController amount;
  final TextEditingController unit;
  SubRecipe? sub;

  Ingredient get value => Ingredient(
    item: item.text.trim(),
    amount: amount.text.trim(),
    unit: unit.text.trim(),
    sub: sub,
  );

  void dispose() {
    item.dispose();
    amount.dispose();
    unit.dispose();
  }
}

class _IngredientEditorState extends State<IngredientEditor> {
  late final List<_Line> _lines = [for (final i in widget.initial) _Line(i)];

  @override
  void dispose() {
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  void _emit() => widget.onChanged([
    for (final l in _lines)
      if (l.item.text.trim().isNotEmpty) l.value,
  ]);

  void _add() {
    setState(() => _lines.add(_Line(const Ingredient(item: ''))));
  }

  void _remove(int i) {
    setState(() => _lines.removeAt(i).dispose());
    _emit();
  }

  Future<void> _editSub(_Line line) async {
    final name = line.item.text.trim().isEmpty
        ? inkL10n(context).widgetsIngredientFallback
        : line.item.text.trim();
    final result = await showInkSheet<SubRecipe>(
      context,
      fullHeight: true,
      builder: (_) => _SubRecipeSheet(name: name, initial: line.sub),
    );
    // The editor can leave the tree while the sheet is up (its page was
    // replaced underneath the root-navigator sheet): nothing to update then.
    if (result == null || !mounted || !_lines.contains(line)) return;
    setState(() => line.sub = result.isEmpty ? null : result);
    _emit();
  }

  static String _subLabel(AppLocalizations l10n, SubRecipe? sub) => sub == null
      ? l10n.widgetsSubRecipeAdd
      : l10n.widgetsSubRecipeSummary(sub.ingredients.length, sub.steps.length);

  @override
  Widget build(BuildContext context) {
    final l10n = inkL10n(context);
    final t = context.type;
    final c = context.ink;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _lines.length; i++)
          Padding(
            key: ObjectKey(_lines[i]),
            padding: const EdgeInsetsDirectional.only(bottom: InkSpace.s3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: TextField(
                        controller: _lines[i].item,
                        style: t.body,
                        onChanged: (_) => _emit(),
                        decoration: InputDecoration(
                          hintText: l10n.widgetsIngredientHint(i + 1),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: InkSpace.s2),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _lines[i].amount,
                        style: t.body,
                        textAlign: TextAlign.center,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => _emit(),
                        decoration: InputDecoration(
                          hintText: l10n.widgetsAmountHint,
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: InkSpace.s2),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _lines[i].unit,
                        style: t.body,
                        textAlign: TextAlign.center,
                        onChanged: (_) => _emit(),
                        decoration: InputDecoration(
                          hintText: l10n.widgetsUnitHint,
                          isDense: true,
                        ),
                      ),
                    ),
                    InkIconButton(
                      icon: InkIcons.close,
                      tooltip: l10n.widgetsIngredientDelete(i + 1),
                      onPressed: () => _remove(i),
                    ),
                  ],
                ),
                if (widget.allowSub)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      // _editSub only awaits a sheet: nothing in it fails.
                      onPressed: () => unawaited(_editSub(_lines[i])),
                      child: Text(
                        _subLabel(l10n, _lines[i].sub),
                        style: t.caption.copyWith(
                          color: _lines[i].sub == null ? c.inkMuted : c.ink,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: InkButton.secondary(
            label: l10n.widgetsIngredientAdd,
            icon: InkIcons.plus,
            compact: true,
            onPressed: _add,
          ),
        ),
      ],
    );
  }
}

/// Numbered preparation steps.
class StepsEditor extends StatefulWidget {
  const StepsEditor({
    required this.initial,
    required this.onChanged,
    super.key,
  });

  final List<String> initial;
  final ValueChanged<List<String>> onChanged;

  @override
  State<StepsEditor> createState() => _StepsEditorState();
}

class _StepsEditorState extends State<StepsEditor> {
  late final List<TextEditingController> _steps = [
    for (final s in widget.initial) TextEditingController(text: s),
  ];

  @override
  void dispose() {
    for (final s in _steps) {
      s.dispose();
    }
    super.dispose();
  }

  void _emit() => widget.onChanged([
    for (final s in _steps)
      if (s.text.trim().isNotEmpty) s.text.trim(),
  ]);

  @override
  Widget build(BuildContext context) {
    final l10n = inkL10n(context);
    final t = context.type;
    final c = context.ink;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _steps.length; i++)
          Padding(
            key: ObjectKey(_steps[i]),
            padding: const EdgeInsetsDirectional.only(bottom: InkSpace.s3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 28,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(top: InkSpace.s3),
                    child: Text(
                      '${i + 1}',
                      style: t.number.copyWith(color: c.inkMuted),
                    ),
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _steps[i],
                    style: t.body,
                    minLines: 1,
                    maxLines: 4,
                    onChanged: (_) => _emit(),
                    decoration: InputDecoration(
                      hintText: l10n.widgetsStepHint(i + 1),
                      isDense: true,
                    ),
                  ),
                ),
                InkIconButton(
                  icon: InkIcons.close,
                  tooltip: l10n.widgetsStepDelete(i + 1),
                  onPressed: () {
                    setState(() => _steps.removeAt(i).dispose());
                    _emit();
                  },
                ),
              ],
            ),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: InkButton.secondary(
            label: l10n.widgetsStepAdd,
            icon: InkIcons.plus,
            compact: true,
            onPressed: () =>
                setState(() => _steps.add(TextEditingController())),
          ),
        ),
      ],
    );
  }
}

class _SubRecipeSheet extends StatefulWidget {
  const _SubRecipeSheet({required this.name, required this.initial});
  final String name;
  final SubRecipe? initial;
  @override
  State<_SubRecipeSheet> createState() => _SubRecipeSheetState();
}

class _SubRecipeSheetState extends State<_SubRecipeSheet> {
  late List<Ingredient> _ingredients = widget.initial?.ingredients ?? const [];
  late List<String> _steps = widget.initial?.steps ?? const [];

  @override
  Widget build(BuildContext context) {
    final l10n = inkL10n(context);
    return InkSheetScaffold(
      title: l10n.widgetsSubRecipeTitle(widget.name),
      subtitle: l10n.widgetsSubRecipeSubtitle,
      primary: InkButton(
        label: l10n.widgetsSubRecipeSave,
        expand: true,
        onPressed: () => Navigator.of(
          context,
        ).pop(SubRecipe(ingredients: _ingredients, steps: _steps)),
      ),
      secondary: widget.initial == null
          ? null
          : InkButton.secondary(
              label: l10n.actionRemove,
              onPressed: () => Navigator.of(context).pop(const SubRecipe()),
            ),
      children: [
        Text(l10n.widgetsIngredients, style: context.type.section),
        const SizedBox(height: InkSpace.s3),
        IngredientEditor(
          initial: _ingredients,
          allowSub: false,
          onChanged: (v) => _ingredients = v,
        ),
        const SizedBox(height: InkSpace.s6),
        Text(l10n.widgetsSteps, style: context.type.section),
        const SizedBox(height: InkSpace.s3),
        StepsEditor(initial: _steps, onChanged: (v) => _steps = v),
      ],
    );
  }
}

/// "Oats 50 g · Milk 200 ml · Banana" — the line under a meal.
String ingredientSummary(List<Ingredient> list, {int max = 4}) {
  final parts = [
    for (final i in list.take(max))
      [i.item, i.amount, i.unit].where((s) => s.trim().isNotEmpty).join(' '),
  ];
  final more = list.length - max;
  return [...parts, if (more > 0) '+$more'].join(' · ');
}
