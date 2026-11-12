import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../models/exchange_food.dart';
import '../../models/exchange_math.dart';
import '../../providers/exchange_food_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/async_value_view.dart';
import '../../widgets/confirm_delete_dialog.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/layout.dart';

/// The exchange bank: foods priced in exchanges rather than in recipes.
///
/// The recipe bank answers "what does the patient cook"; this answers "what
/// is this worth", which is what an exchange-based plan is assembled from.
class ExchangeBankScreen extends ConsumerWidget {
  const ExchangeBankScreen({super.key});

  Future<void> _openEditor(
    BuildContext context,
    WidgetRef ref, {
    ExchangeFood? existing,
  }) async {
    final result = await showDialog<ExchangeFood>(
      context: context,
      builder: (context) => _ExchangeFoodEditorDialog(existing: existing),
    );
    if (result == null) return;
    final notifier = ref.read(exchangeFoodListProvider.notifier);
    if (existing == null) {
      await notifier.create(result);
    } else {
      await notifier.updateFood(result);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final foods = ref.watch(exchangeFoodListProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('بنك الحصص الغذائية')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('صنف جديد'),
      ),
      body: PageBody(
        padding: EdgeInsets.zero,
        child: AsyncValueView<ExchangeFood>(
          value: foods,
          onRetry: () => ref.read(exchangeFoodListProvider.notifier).refresh(),
          emptyBuilder: (context) => const EmptyState(
            icon: Icons.swap_horiz_outlined,
            title: 'لا توجد أصناف في بنك الحصص بعد',
            subtitle: 'مثال: بيضتان = حصتان بروتين',
          ),
          data: (context, list) => ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (context, i) {
              final f = list[i];
              final measure = [
                if (f.householdMeasure != null &&
                    f.householdMeasure!.isNotEmpty)
                  f.householdMeasure!,
                if (f.grams != null && f.grams! > 0) '${f.grams!.round()} غ',
              ].join(' • ');

              return Card(
                child: ListTile(
                  title: Text(f.name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (measure.isNotEmpty)
                        Text(
                          measure,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      const SizedBox(height: 2),
                      Text(
                        f.summaryAr,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.blue,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  onTap: () => _openEditor(context, ref, existing: f),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      if (await confirmDelete(
                        context,
                        title: 'حذف "${f.name}"؟',
                      )) {
                        await ref
                            .read(exchangeFoodListProvider.notifier)
                            .delete(f.id);
                      }
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ExchangeFoodEditorDialog extends StatefulWidget {
  const _ExchangeFoodEditorDialog({this.existing});
  final ExchangeFood? existing;

  @override
  State<_ExchangeFoodEditorDialog> createState() =>
      _ExchangeFoodEditorDialogState();
}

class _ExchangeFoodEditorDialogState extends State<_ExchangeFoodEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _measure;
  late final TextEditingController _grams;
  late final TextEditingController _notes;

  /// One field per group rather than an add/remove list: there are only
  /// six groups, and a fixed grid makes a multi-group food (pizza) as easy
  /// to enter as a single-group one (an egg).
  late final Map<ExchangeGroup, TextEditingController> _counts;

  @override
  void initState() {
    super.initState();
    final f = widget.existing;
    _name = TextEditingController(text: f?.name ?? '');
    _measure = TextEditingController(text: f?.householdMeasure ?? '');
    _grams = TextEditingController(
      text: f?.grams == null ? '' : _trim(f!.grams!),
    );
    _notes = TextEditingController(text: f?.notes ?? '');

    final existingCounts = <ExchangeGroup, double>{
      for (final a in f?.allocations ?? const <ExchangeAllocation>[])
        a.group: a.count,
    };
    _counts = {
      for (final g in ExchangeGroup.values)
        g: TextEditingController(
          text: existingCounts[g] == null ? '' : _trim(existingCounts[g]!),
        ),
    };
  }

  static String _trim(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toString();

  @override
  void dispose() {
    _name.dispose();
    _measure.dispose();
    _grams.dispose();
    _notes.dispose();
    for (final c in _counts.values) {
      c.dispose();
    }
    super.dispose();
  }

  List<ExchangeAllocation> get _allocations => [
    for (final entry in _counts.entries)
      if ((double.tryParse(entry.value.text.trim()) ?? 0) > 0)
        ExchangeAllocation(
          group: entry.key,
          count: double.parse(entry.value.text.trim()),
        ),
  ];

  @override
  Widget build(BuildContext context) {
    final allocations = _allocations;
    final macros = ExchangeFood(
      id: '',
      name: '',
      allocations: allocations,
    ).macros();

    return AlertDialog(
      title: Text(widget.existing == null ? 'صنف جديد' : 'تعديل الصنف'),
      content: Form(
        key: _formKey,
        onChanged: () => setState(() {}),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'الاسم'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _measure,
                      decoration: const InputDecoration(
                        labelText: 'المقياس المنزلي',
                        hintText: '٢ حبة',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _grams,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'الوزن',
                        suffixText: 'غ',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  'كم حصة يساوي هذا الصنف؟',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              const SizedBox(height: 4),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  'اترك الحقل فارغًا للمجموعات غير المعنية. صنف واحد قد '
                  'يقع في أكثر من مجموعة.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: 10),
              for (final group in ExchangeGroup.values) ...[
                _groupField(group),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 6),
              _macroPreview(context, macros, allocations.isEmpty),
              const SizedBox(height: 10),
              TextFormField(
                controller: _notes,
                decoration: const InputDecoration(labelText: 'ملاحظات'),
                minLines: 1,
                maxLines: 3,
              ),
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
          onPressed: allocations.isEmpty
              ? null
              : () {
                  if (!_formKey.currentState!.validate()) return;
                  final grams = double.tryParse(_grams.text.trim());
                  Navigator.pop(
                    context,
                    ExchangeFood(
                      id: widget.existing?.id ?? const Uuid().v4(),
                      name: _name.text.trim(),
                      householdMeasure: _measure.text.trim().isEmpty
                          ? null
                          : _measure.text.trim(),
                      grams: (grams != null && grams > 0) ? grams : null,
                      allocations: allocations,
                      notes: _notes.text.trim().isEmpty
                          ? null
                          : _notes.text.trim(),
                      createdAt: widget.existing?.createdAt,
                    ),
                  );
                },
          child: const Text('حفظ'),
        ),
      ],
    );
  }

  Widget _groupField(ExchangeGroup group) {
    final v = ExchangeSolver.valueOf(group);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(group.labelAr),
              Text(
                'الحصة: كارب ${v.carbGrams.round()} · بروتين '
                '${v.proteinGrams.round()} · دهون ${v.fatGrams.round()} غ',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 86,
          child: TextFormField(
            controller: _counts[group],
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
            ],
            textAlign: TextAlign.center,
            decoration: const InputDecoration(isDense: true, hintText: '—'),
          ),
        ),
      ],
    );
  }

  Widget _macroPreview(
    BuildContext context,
    MacroGrams macros,
    bool empty,
  ) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(
      color: (empty ? AppColors.danger : AppColors.aqua).withValues(
        alpha: 0.09,
      ),
      borderRadius: BorderRadius.circular(AppRadius.control),
    ),
    child: Text(
      empty
          ? 'أدخل حصة واحدة على الأقل'
          : 'كارب ${macros.carb.round()} غ · بروتين '
                '${macros.protein.round()} غ · دهون ${macros.fat.round()} غ '
                '≈ ${macros.kcal.round()} سعرة',
      style: Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
    ),
  );
}
