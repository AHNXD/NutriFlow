import 'package:flutter/material.dart';

import '../models/ingredient.dart';
import '../theme/app_theme.dart';
import 'steps_list_editor.dart';

/// Dynamic "add/remove ingredient row" editor shared by the recipe form and
/// the helper-drink form (both store ingredients the same way, see
/// schema.sql `ingredients jsonb`).
///
/// Each row can also carry a sub-recipe — the mayonnaise inside a shawarma
/// has its own ingredients and method. That is edited in a dialog rather
/// than inline: it is the exception, and nesting a second full editor into
/// every row would bury the common case.
class IngredientListEditor extends StatefulWidget {
  const IngredientListEditor({
    super.key,
    required this.initial,
    required this.onChanged,
    this.allowSubRecipes = true,
  });

  final List<Ingredient> initial;
  final ValueChanged<List<Ingredient>> onChanged;

  /// False inside a sub-recipe's own editor, which keeps nesting to one
  /// level (see [SubRecipe]).
  final bool allowSubRecipes;

  @override
  State<IngredientListEditor> createState() => _IngredientListEditorState();
}

class _IngredientListEditorState extends State<IngredientListEditor> {
  late List<_Row> _rows;

  @override
  void initState() {
    super.initState();
    _rows = widget.initial.isEmpty
        ? [_Row()]
        : widget.initial.map(_Row.fromIngredient).toList();
  }

  void _emit() {
    widget.onChanged(
      _rows
          .where((r) => r.item.text.trim().isNotEmpty)
          .map(
            (r) => Ingredient(
              item: r.item.text.trim(),
              amount: r.amount.text.trim(),
              unit: r.unit.text.trim(),
              sub: r.sub,
            ),
          )
          .toList(),
    );
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _editSub(int index) async {
    final row = _rows[index];
    final name = row.item.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('اكتب اسم المكوّن أولًا')));
      return;
    }
    final result = await showDialog<SubRecipe>(
      context: context,
      builder: (_) => _SubRecipeDialog(name: name, initial: row.sub),
    );
    if (result == null) return;
    setState(() {
      row.sub = result.isEmpty ? null : result;
      _emit();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('المكونات', style: Theme.of(context).textTheme.titleSmall),
            const Spacer(),
            TextButton.icon(
              onPressed: () => setState(() => _rows.add(_Row())),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('إضافة مكوّن'),
            ),
          ],
        ),
        for (var i = 0; i < _rows.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _rows[i].item,
                        decoration: const InputDecoration(hintText: 'المكوّن'),
                        onChanged: (_) => _emit(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _rows[i].amount,
                        decoration: const InputDecoration(hintText: 'الكمية'),
                        onChanged: (_) => _emit(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _rows[i].unit,
                        decoration: const InputDecoration(hintText: 'الوحدة'),
                        onChanged: (_) => _emit(),
                      ),
                    ),
                    if (widget.allowSubRecipes)
                      IconButton(
                        tooltip: 'تحضير هذا المكوّن',
                        onPressed: () => _editSub(i),
                        icon: Icon(
                          _rows[i].sub != null
                              ? Icons.menu_book
                              : Icons.menu_book_outlined,
                          size: 19,
                          color: _rows[i].sub != null
                              ? AppColors.violet
                              : AppColors.inkMuted,
                        ),
                      ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: _rows.length == 1
                          ? null
                          : () => setState(() {
                              _rows[i].dispose();
                              _rows.removeAt(i);
                              _emit();
                            }),
                    ),
                  ],
                ),
                if (_rows[i].sub != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 4, top: 6),
                    child: _SubSummary(
                      sub: _rows[i].sub!,
                      onEdit: () => _editSub(i),
                      onRemove: () => setState(() {
                        _rows[i].sub = null;
                        _emit();
                      }),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Compact "this ingredient has a method" strip under the row.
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
    final parts = <String>[
      if (sub.ingredients.isNotEmpty) '${sub.ingredients.length} مكوّنات',
      if (sub.steps.isNotEmpty) '${sub.steps.length} خطوات',
    ];

    return Material(
      color: AppColors.violet.withValues(alpha: 0.07),
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(AppRadius.control),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
          child: Row(
            children: [
              const Icon(
                Icons.subdirectory_arrow_left,
                size: 15,
                color: AppColors.violet,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'له طريقة تحضير — ${parts.join(' · ')}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.indigo,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'إزالة طريقة التحضير',
                visualDensity: VisualDensity.compact,
                onPressed: onRemove,
                icon: const Icon(Icons.close, size: 15),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubRecipeDialog extends StatefulWidget {
  const _SubRecipeDialog({required this.name, this.initial});

  final String name;
  final SubRecipe? initial;

  @override
  State<_SubRecipeDialog> createState() => _SubRecipeDialogState();
}

class _SubRecipeDialogState extends State<_SubRecipeDialog> {
  late List<Ingredient> _ingredients =
      widget.initial?.ingredients ?? const <Ingredient>[];
  late List<String> _steps = widget.initial?.steps ?? const <String>[];

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('تحضير: ${widget.name}'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'مكوّنات وطريقة تحضير هذا المكوّن وحده — تظهر تحته في ملف الـPDF.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              IngredientListEditor(
                initial: _ingredients,
                // One level only.
                allowSubRecipes: false,
                onChanged: (v) => _ingredients = v,
              ),
              const SizedBox(height: 14),
              StepsListEditor(initial: _steps, onChanged: (v) => _steps = v),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            SubRecipe(ingredients: _ingredients, steps: _steps),
          ),
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}

class _Row {
  final TextEditingController item;
  final TextEditingController amount;
  final TextEditingController unit;
  SubRecipe? sub;

  _Row()
    : item = TextEditingController(),
      amount = TextEditingController(),
      unit = TextEditingController();

  factory _Row.fromIngredient(Ingredient i) {
    final row = _Row();
    row.item.text = i.item;
    row.amount.text = i.amount;
    row.unit.text = i.unit;
    row.sub = i.hasSub ? i.sub : null;
    return row;
  }

  void dispose() {
    item.dispose();
    amount.dispose();
    unit.dispose();
  }
}
