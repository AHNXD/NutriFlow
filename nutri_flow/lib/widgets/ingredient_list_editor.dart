import 'package:flutter/material.dart';

import '../models/ingredient.dart';
import '../theme/tokens.dart';
import '../ui/buttons.dart';
import '../ui/dialogs.dart';
import '../ui/fields.dart';
import '../ui/form_surfaces.dart';
import '../ui/panel.dart';
import 'steps_list_editor.dart';

/// Add/remove ingredient rows, shared by the recipe, drink and meal forms
/// (all store ingredients the same way, see schema.sql `ingredients jsonb`).
///
/// Each row can carry a sub-recipe — the mayonnaise inside a shawarma has
/// its own ingredients and method. That opens in a sheet: it is the
/// exception, and a second full editor in every row would bury the common
/// case.
///
/// Each ingredient is a framed group of labelled fields with its own
/// actions. On a narrow width the amount and unit move to a second line so
/// nothing truncates.
class IngredientListEditor extends StatefulWidget {
  const IngredientListEditor({
    super.key,
    required this.initial,
    required this.onChanged,
    this.allowSubRecipes = true,
    this.label = 'المكونات',
    this.optional = true,
  });

  final List<Ingredient> initial;
  final ValueChanged<List<Ingredient>> onChanged;

  /// False inside a sub-recipe's own editor, which keeps nesting to one
  /// level (see [SubRecipe]).
  final bool allowSubRecipes;
  final String label;
  final bool optional;

  @override
  State<IngredientListEditor> createState() => _IngredientListEditorState();
}

class _IngredientListEditorState extends State<IngredientListEditor> {
  late final List<_Row> _rows = widget.initial.isEmpty
      ? [_Row()]
      : [for (final i in widget.initial) _Row.fromIngredient(i)];

  void _emit() {
    AppFormScope.maybeOf(context)?.markDirty();
    widget.onChanged([
      for (final r in _rows)
        if (r.item.text.trim().isNotEmpty)
          Ingredient(
            item: r.item.text.trim(),
            amount: r.amount.text.trim(),
            unit: r.unit.text.trim(),
            sub: r.sub,
          ),
    ]);
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _remove(int i) => setState(() {
    _rows.removeAt(i).dispose();
    if (_rows.isEmpty) _rows.add(_Row());
    _emit();
  });

  Future<void> _editSub(int index) async {
    final row = _rows[index];
    final name = row.item.text.trim();
    if (name.isEmpty) {
      showFeedback(
        context,
        'اكتب اسم المكوّن أولًا، ثم أضف طريقة تحضيره.',
        kind: FeedbackKind.error,
      );
      return;
    }
    final result = await showEditorSheet<SubRecipe>(
      context,
      builder: (_) => _SubRecipeSheet(name: name, initial: row.sub),
    );
    if (result == null || !mounted) return;
    setState(() {
      row.sub = result.isEmpty ? null : result;
      _emit();
    });
  }

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: m.s3,
      children: [
        Row(
          children: [
            Expanded(
              child: FieldLabel(widget.label, optional: widget.optional),
            ),
            AppButton.ghost(
              label: 'إضافة مكوّن',
              icon: Icons.add,
              onPressed: () => setState(() => _rows.add(_Row())),
            ),
          ],
        ),
        for (var i = 0; i < _rows.length; i++)
          _IngredientRow(
            key: ObjectKey(_rows[i]),
            row: _rows[i],
            number: i + 1,
            allowSub: widget.allowSubRecipes,
            canRemove: _rows.length > 1 || _rows.first.item.text.isNotEmpty,
            onChanged: _emit,
            onRemove: () => _remove(i),
            onEditSub: () => _editSub(i),
            onRemoveSub: () => setState(() {
              _rows[i].sub = null;
              _emit();
            }),
          ),
      ],
    );
  }
}

class _IngredientRow extends StatelessWidget {
  const _IngredientRow({
    super.key,
    required this.row,
    required this.number,
    required this.allowSub,
    required this.canRemove,
    required this.onChanged,
    required this.onRemove,
    required this.onEditSub,
    required this.onRemoveSub,
  });

  final _Row row;
  final int number;
  final bool allowSub;
  final bool canRemove;
  final VoidCallback onChanged;
  final VoidCallback onRemove;
  final VoidCallback onEditSub;
  final VoidCallback onRemoveSub;

  Widget _field(
    TextEditingController c,
    String label,
    String example, {
    TextInputAction? action,
  }) => AppTextField(
    label: label,
    controller: c,
    hint: example,
    showOptional: false,
    textInputAction: action ?? TextInputAction.next,
    onChanged: (_) => onChanged(),
  );

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final item = _field(row.item, 'المكوّن', 'مثل: بيض');
    final amount = _field(row.amount, 'الكمية', 'مثل: 2');
    final unit = _field(row.unit, 'الوحدة', 'مثل: حبة');

    // One framed group per ingredient, so it is clear what each action
    // applies to. Labels sit above the fields, like every field in the app.
    return Semantics(
      container: true,
      label: 'المكوّن $number',
      child: DecoratedBox(
        decoration: panelDecoration(context),
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(m.s4, m.s3, m.s4, m.s1),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: m.s3,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth < m.formMaxWidth * 0.75) {
                    return Column(
                      spacing: m.s3,
                      children: [
                        item,
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: amount),
                            SizedBox(width: m.s3),
                            Expanded(child: unit),
                          ],
                        ),
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: item),
                      SizedBox(width: m.s3),
                      Expanded(flex: 2, child: amount),
                      SizedBox(width: m.s3),
                      Expanded(flex: 2, child: unit),
                    ],
                  );
                },
              ),
              if (row.sub != null)
                _SubSummary(
                  sub: row.sub!,
                  onEdit: onEditSub,
                  onRemove: onRemoveSub,
                ),
              // Wraps onto two lines at large text sizes.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: m.s2,
                children: [
                  if (allowSub && row.sub == null)
                    AppButton.ghost(
                      label: 'إضافة طريقة تحضير',
                      icon: Icons.menu_book_outlined,
                      onPressed: onEditSub,
                    ),
                  AppButton.subtle(
                    label: 'حذف المكوّن',
                    onPressed: canRemove ? onRemove : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "This ingredient has its own method" strip under the row.
class _SubSummary extends StatelessWidget {
  const _SubSummary({
    required this.sub,
    required this.onEdit,
    required this.onRemove,
  });

  final SubRecipe sub;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final parts = <String>[
      if (sub.ingredients.isNotEmpty) '${sub.ingredients.length} مكوّنات',
      if (sub.steps.isNotEmpty) '${sub.steps.length} خطوات',
    ];
    return Material(
      color: p.accentWeak,
      borderRadius: m.controlRadius,
      child: InkWell(
        onTap: onEdit,
        borderRadius: m.controlRadius,
        child: Padding(
          padding: EdgeInsetsDirectional.only(start: m.s3),
          child: Row(
            children: [
              Icon(
                Icons.subdirectory_arrow_left,
                size: m.iconSmall,
                color: p.accent,
              ),
              SizedBox(width: m.s2),
              Expanded(
                child: Text(
                  'له طريقة تحضير · ${parts.join(' · ')}',
                  style: context.text.bodyMedium?.copyWith(color: p.accent),
                ),
              ),
              AppIconButton(
                icon: Icons.close,
                tooltip: 'إزالة طريقة التحضير',
                onPressed: onRemove,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubRecipeSheet extends StatefulWidget {
  const _SubRecipeSheet({required this.name, this.initial});

  final String name;
  final SubRecipe? initial;

  @override
  State<_SubRecipeSheet> createState() => _SubRecipeSheetState();
}

class _SubRecipeSheetState extends State<_SubRecipeSheet> {
  late List<Ingredient> _ingredients =
      widget.initial?.ingredients ?? const <Ingredient>[];
  late List<String> _steps = widget.initial?.steps ?? const <String>[];

  @override
  Widget build(BuildContext context) {
    return EditorSheet(
      title: 'تحضير: ${widget.name}',
      submitLabel: 'حفظ طريقة التحضير',
      onSubmit: () async => SubRecipe(ingredients: _ingredients, steps: _steps),
      children: [
        Text(
          'مكوّنات هذا المكوّن وطريقة تحضيره وحده. تظهر تحته في ملف الخطة.',
          style: context.text.bodyMedium?.copyWith(
            color: context.palette.inkMuted,
          ),
        ),
        IngredientListEditor(
          initial: _ingredients,
          allowSubRecipes: false, // one level only
          onChanged: (v) => _ingredients = v,
        ),
        StepsListEditor(initial: _steps, onChanged: (v) => _steps = v),
      ],
    );
  }
}

class _Row {
  _Row()
    : item = TextEditingController(),
      amount = TextEditingController(),
      unit = TextEditingController();

  factory _Row.fromIngredient(Ingredient i) => _Row()
    ..item.text = i.item
    ..amount.text = i.amount
    ..unit.text = i.unit
    ..sub = i.hasSub ? i.sub : null;

  final TextEditingController item;
  final TextEditingController amount;
  final TextEditingController unit;
  SubRecipe? sub;

  void dispose() {
    item.dispose();
    amount.dispose();
    unit.dispose();
  }
}
