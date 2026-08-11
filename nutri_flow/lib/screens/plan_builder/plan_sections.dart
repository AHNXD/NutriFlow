import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/food_list_item.dart';
import '../../models/plan_supplement.dart';
import '../../models/supplement.dart';
import '../../models/tip.dart';
import '../../providers/drink_supplement_providers.dart';
import '../../providers/food_list_providers.dart';
import '../../providers/plan_providers.dart';
import '../../providers/tips_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/confirm_delete_dialog.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/layout.dart';

/// The plan-level sections, one per tab of [PlanDetailScreen].
///
/// These were a single "extras" tab that stacked drinks, supplements and the
/// closing message into one long scroll. Each is now its own tab, so the
/// dietitian sees one decision at a time.

/// Shared shell: resolves the plan, shows a spinner/error, and lays the
/// body out with the standard page width.
class _SectionScaffold extends ConsumerWidget {
  const _SectionScaffold({required this.planId, required this.builder});

  final String planId;
  final Widget Function(BuildContext, WidgetRef, PlanDetailState) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(planDetailProvider(planId))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('تعذّر التحميل: $e')),
          data: (state) => PageBody(
            padding: EdgeInsets.zero,
            child: builder(context, ref, state),
          ),
        );
  }
}

const _listPadding = EdgeInsets.fromLTRB(16, 16, 16, 96);

// ---------------------------------------------------------------- drinks

class PlanDrinksView extends ConsumerWidget {
  const PlanDrinksView({super.key, required this.planId});
  final String planId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bank = ref.watch(helperDrinkListProvider);

    return _SectionScaffold(
      planId: planId,
      builder: (context, ref, state) => bank.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('تعذّر تحميل بنك المشروبات: $e')),
        data: (drinks) => drinks.isEmpty
            ? const EmptyState(
                icon: Icons.local_drink_outlined,
                title: 'بنك المشروبات فارغ',
                subtitle:
                    'يمكن إضافة مشروبات من الشاشة الرئيسية ثم اختيارها هنا',
              )
            : ListView(
                padding: _listPadding,
                children: [
                  _SectionHint(
                    'المشروبات المختارة تظهر في صفحة المشروبات المساعدة من '
                    'ملف الـPDF.',
                  ),
                  Card(
                    child: Column(
                      children: [
                        for (final drink in drinks)
                          CheckboxListTile(
                            title: Text(drink.name),
                            subtitle: drink.timing != null
                                ? Text(drink.timing!)
                                : null,
                            value: state.drinkIds.contains(drink.id),
                            onChanged: (checked) {
                              final updated = [...state.drinkIds];
                              if (checked == true) {
                                updated.add(drink.id);
                              } else {
                                updated.remove(drink.id);
                              }
                              ref
                                  .read(planDetailProvider(planId).notifier)
                                  .setDrinks(updated);
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

// ----------------------------------------------------------- supplements

class PlanSupplementsView extends ConsumerWidget {
  const PlanSupplementsView({super.key, required this.planId});
  final String planId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bank = ref.watch(supplementListProvider);

    return _SectionScaffold(
      planId: planId,
      builder: (context, ref, state) => Stack(
        children: [
          if (state.supplements.isEmpty)
            const EmptyState(
              icon: Icons.medication_outlined,
              title: 'لا توجد مكملات في هذه الخطة',
              subtitle: 'يمكن إضافة مكمّل من الزر في الأسفل',
            )
          else
            ListView(
              padding: _listPadding,
              children: [
                Card(
                  child: Column(
                    children: [
                      for (final ps in state.supplements)
                        ListTile(
                          title: Text(
                            _supplementName(bank.valueOrNull, ps.supplementId),
                          ),
                          subtitle: Text(
                            [
                              if (ps.dose?.isNotEmpty == true)
                                'الجرعة: ${ps.dose}',
                              if (ps.timing?.isNotEmpty == true)
                                'التوقيت: ${ps.timing}',
                            ].join(' • '),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              if (await confirmDelete(
                                context,
                                title: 'حذف هذا المكمّل من الخطة؟',
                              )) {
                                await ref
                                    .read(planDetailProvider(planId).notifier)
                                    .removeSupplement(ps.id);
                              }
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          Positioned(
            bottom: 16,
            left: 16,
            child: FloatingActionButton.extended(
              heroTag: 'add-supplement',
              onPressed: bank.valueOrNull == null
                  ? null
                  : () async {
                      final result = await showDialog<PlanSupplement>(
                        context: context,
                        builder: (context) => _PlanSupplementDialog(
                          planId: planId,
                          bank: bank.value!,
                        ),
                      );
                      if (result == null) return;
                      await ref
                          .read(planDetailProvider(planId).notifier)
                          .addSupplement(result);
                    },
              icon: const Icon(Icons.add),
              label: const Text('إضافة مكمّل'),
            ),
          ),
        ],
      ),
    );
  }

  String _supplementName(List<Supplement>? bank, String? id) {
    if (bank == null || id == null) return 'مكمّل';
    return bank.where((s) => s.id == id).map((s) => s.name).firstOrNull ??
        'مكمّل محذوف من البنك';
  }
}

// ------------------------------------------------------------ food lists

/// Picks which allowed/forbidden items this plan prints.
///
/// The bank in `food_lists` is shared by every plan, which is why every
/// exported plan used to carry identical lists. Nothing selected here means
/// the PDF leaves those pages out entirely — there is no "show everything"
/// fallback.
class PlanFoodListsView extends ConsumerWidget {
  const PlanFoodListsView({
    super.key,
    required this.planId,
    required this.listType,
  });

  final String planId;

  /// `allowed` or `forbidden`.
  final String listType;

  bool get _isAllowed => listType == 'allowed';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bank = ref.watch(foodListProvider);

    return _SectionScaffold(
      planId: planId,
      builder: (context, ref, state) => bank.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('تعذّر تحميل القوائم: $e')),
        data: (all) {
          final items = all.where((i) => i.listType.value == listType).toList();
          if (items.isEmpty) {
            return EmptyState(
              icon: _isAllowed ? Icons.check_circle_outline : Icons.block,
              title: _isAllowed
                  ? 'لا توجد أصناف مسموحة في البنك'
                  : 'لا توجد أصناف ممنوعة في البنك',
              subtitle:
                  'يمكن إضافتها من شاشة "المسموح والممنوع" ثم اختيارها هنا',
            );
          }

          final idsOfType = items.map((i) => i.id).toList();
          final selected = state.foodListIds.where(idsOfType.contains).toList();

          void save(List<String> next) => ref
              .read(planDetailProvider(planId).notifier)
              .setFoodLists(selected: next, allIdsOfType: idsOfType);

          // Grouped by category, the way the PDF prints them.
          final byCategory = <String, List<FoodListItem>>{};
          for (final item in items) {
            byCategory.putIfAbsent(item.category, () => []).add(item);
          }

          return ListView(
            padding: _listPadding,
            children: [
              _SectionHint(
                selected.isEmpty
                    ? 'لم يُختر أي صنف — لن تظهر صفحة المسموح والممنوع في '
                          'ملف الـPDF.'
                    : 'المختار: ${selected.length} من ${items.length}',
              ),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: selected.length == items.length
                        ? null
                        : () => save(idsOfType),
                    icon: const Icon(Icons.done_all, size: 18),
                    label: const Text('اختيار الكل'),
                  ),
                  TextButton.icon(
                    onPressed: selected.isEmpty ? null : () => save(const []),
                    icon: const Icon(Icons.remove_done, size: 18),
                    label: const Text('إلغاء الكل'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              for (final entry in byCategory.entries)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: Text(
                          entry.key,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: _isAllowed
                                    ? AppColors.success
                                    : AppColors.danger,
                              ),
                        ),
                      ),
                      for (final item in entry.value)
                        CheckboxListTile(
                          dense: true,
                          title: Text(item.item),
                          value: selected.contains(item.id),
                          onChanged: (checked) {
                            final next = [...selected];
                            if (checked == true) {
                              next.add(item.id);
                            } else {
                              next.remove(item.id);
                            }
                            save(next);
                          },
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// --------------------------------------------------------- closing message

/// Three explicit choices rather than an edit dialog: the dietitian says up
/// front whether the last page uses the built-in line, a saved tip, or their
/// own wording.
enum _ClosingSource { standard, bank, custom }

class PlanClosingView extends ConsumerStatefulWidget {
  const PlanClosingView({super.key, required this.planId});
  final String planId;

  @override
  ConsumerState<PlanClosingView> createState() => _PlanClosingViewState();
}

class _PlanClosingViewState extends ConsumerState<PlanClosingView> {
  _ClosingSource? _source;
  final _custom = TextEditingController();

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  void _save(String? message) => ref
      .read(planDetailProvider(widget.planId).notifier)
      .updateClosingMessage(message);

  @override
  Widget build(BuildContext context) {
    final tips = ref.watch(tipListProvider).valueOrNull ?? const <Tip>[];

    return _SectionScaffold(
      planId: widget.planId,
      builder: (context, ref, state) {
        final current = state.plan.closingMessage;
        final isDefault = current == null || current.trim().isEmpty;

        // Infer the mode on first build from what the plan already holds.
        final source =
            _source ??
            (isDefault
                ? _ClosingSource.standard
                : tips.any((t) => t.text == current)
                ? _ClosingSource.bank
                : _ClosingSource.custom);
        if (source == _ClosingSource.custom && _custom.text.isEmpty) {
          _custom.text = current ?? '';
        }

        return ListView(
          padding: _listPadding,
          children: [
            _SectionHint('تظهر في آخر صفحة من ملف الـPDF.'),
            Card(
              child: RadioGroup<_ClosingSource>(
                groupValue: source,
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _source = v);
                  // Switching back to the built-in line is itself the
                  // change; the other two need a further choice first.
                  if (v == _ClosingSource.standard) _save(null);
                },
                child: Column(
                  children: [
                    const RadioListTile<_ClosingSource>(
                      value: _ClosingSource.standard,
                      title: Text('الرسالة الافتراضية'),
                      subtitle: Text('كل خطوة تقرّبك من هدفك'),
                    ),
                    RadioListTile<_ClosingSource>(
                      value: _ClosingSource.bank,
                      enabled: tips.isNotEmpty,
                      title: const Text('من بنك النصائح'),
                      subtitle: Text(
                        tips.isEmpty
                            ? 'البنك فارغ — أضف نصائح أولًا'
                            : '${tips.length} نصيحة متاحة',
                      ),
                    ),
                    const RadioListTile<_ClosingSource>(
                      value: _ClosingSource.custom,
                      title: Text('رسالة مخصصة'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (source == _ClosingSource.bank)
              Card(
                child: RadioGroup<String>(
                  groupValue: current,
                  onChanged: _save,
                  child: Column(
                    children: [
                      for (final tip in tips)
                        RadioListTile<String>(
                          value: tip.text,
                          title: Text(tip.text),
                          subtitle: Text(tip.category.labelAr),
                        ),
                    ],
                  ),
                ),
              ),
            if (source == _ClosingSource.custom)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      TextField(
                        controller: _custom,
                        minLines: 2,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          hintText: 'رسالة تظهر في آخر صفحة...',
                        ),
                      ),
                      const SizedBox(height: 10),
                      FilledButton(
                        onPressed: () {
                          final text = _custom.text.trim();
                          _save(text.isEmpty ? null : text);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('تم الحفظ')),
                          );
                        },
                        child: const Text('حفظ'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------------------ bits

class _SectionHint extends StatelessWidget {
  const _SectionHint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(text, style: Theme.of(context).textTheme.bodySmall),
    );
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}

class _PlanSupplementDialog extends StatefulWidget {
  const _PlanSupplementDialog({required this.planId, required this.bank});
  final String planId;
  final List<Supplement> bank;

  @override
  State<_PlanSupplementDialog> createState() => _PlanSupplementDialogState();
}

class _PlanSupplementDialogState extends State<_PlanSupplementDialog> {
  Supplement? _selected;
  final _dose = TextEditingController();
  final _timing = TextEditingController();
  final _notes = TextEditingController();

  @override
  void dispose() {
    _dose.dispose();
    _timing.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _applyDefaults(Supplement s) {
    _dose.text = s.defaultDose ?? '';
    _timing.text = s.defaultTiming ?? '';
    _notes.text = s.defaultNotes ?? '';
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('إضافة مكمّل للخطة'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<Supplement>(
              initialValue: _selected,
              decoration: const InputDecoration(labelText: 'من بنك المكملات'),
              items: widget.bank
                  .map((s) => DropdownMenuItem(value: s, child: Text(s.name)))
                  .toList(),
              onChanged: (s) => setState(() {
                _selected = s;
                if (s != null) _applyDefaults(s);
              }),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _dose,
              decoration: const InputDecoration(labelText: 'الجرعة'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _timing,
              decoration: const InputDecoration(labelText: 'التوقيت'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notes,
              decoration: const InputDecoration(labelText: 'ملاحظات'),
              minLines: 1,
              maxLines: 3,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _selected == null
              ? null
              : () => Navigator.pop(
                  context,
                  PlanSupplement(
                    id: '',
                    planId: widget.planId,
                    supplementId: _selected!.id,
                    dose: _dose.text.trim().isEmpty ? null : _dose.text.trim(),
                    timing: _timing.text.trim().isEmpty
                        ? null
                        : _timing.text.trim(),
                    notes: _notes.text.trim().isEmpty
                        ? null
                        : _notes.text.trim(),
                  ),
                ),
          child: const Text('إضافة'),
        ),
      ],
    );
  }
}
