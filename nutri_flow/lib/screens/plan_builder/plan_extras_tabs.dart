import 'dart:async';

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
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../ui/buttons.dart';
import '../../ui/content_width.dart';
import '../../ui/dialogs.dart';
import '../../ui/fields.dart';
import '../../ui/form_surfaces.dart';
import '../../ui/page.dart';
import '../../ui/panel.dart';
import '../../ui/states.dart';
import '../../ui/ui_strings.dart';
import '../drinks_bank/drink_form_screen.dart';
import '../food_lists/food_lists_screen.dart';

/// A tab's scrolling body: page width, a little room at the bottom.
const _supplementsHint = 'تظهر في ملف الخطة بالجرعة والتوقيت المكتوبين هنا.';

class _TabBody extends StatelessWidget {
  const _TabBody({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return SingleChildScrollView(
      child: ContentWidth(
        size: ContentSize.form,
        top: m.s4,
        bottom: m.s12,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

/// One line under a section heading saying what the section does in the PDF.
class _Hint extends StatelessWidget {
  const _Hint(this.text, {this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final p = context.palette;
    return Padding(
      padding: EdgeInsetsDirectional.only(bottom: m.s3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Padding(
              padding: EdgeInsetsDirectional.only(top: m.s1 / 2),
              child: Icon(icon, size: m.iconSmall, color: p.inkMuted),
            ),
            SizedBox(width: m.s2),
          ],
          Expanded(
            child: Text(
              text,
              style: context.text.bodyMedium?.copyWith(color: p.inkMuted),
            ),
          ),
        ],
      ),
    );
  }
}

/// Skeleton for a checklist while its bank loads.
class _LoadingPanel extends StatelessWidget {
  const _LoadingPanel({this.count = 3});

  final int count;

  @override
  Widget build(BuildContext context) => DelayedReveal(
    child: Panel(children: [SkeletonRows(count: count, withLeading: false)]),
  );
}

// ---------------------------------------------------------------- drinks

/// Helper drinks printed on the plan's drinks page.
class PlanDrinksTab extends ConsumerWidget {
  const PlanDrinksTab({super.key, required this.planId});

  final String planId;

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    String id,
    bool on,
  ) async {
    // Read the latest selection at tap time, not the one captured at build,
    // so two quick taps both count.
    final current =
        ref.read(planDetailProvider(planId)).valueOrNull?.drinkIds ?? const [];
    final next = on
        ? {...current, id}.toList()
        : current.where((x) => x != id).toList();
    await runWithFeedback(
      context,
      () => ref.read(planDetailProvider(planId).notifier).setDrinks(next),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(
      planDetailProvider(
        planId,
      ).select((s) => s.valueOrNull?.drinkIds ?? const []),
    );
    final bank = ref.watch(helperDrinkListProvider);
    return _TabBody(
      children: [
        const _Hint(
          'المشروبات المختارة تظهر بتوقيتها في صفحة المشروبات من ملف الخطة.',
        ),
        bank.when(
          skipLoadingOnRefresh: true,
          loading: () => const _LoadingPanel(),
          error: (e, _) => Panel(
            children: [
              ErrorMessage(
                error: e,
                onRetry: () => ref.invalidate(helperDrinkListProvider),
              ),
            ],
          ),
          data: (drinks) => drinks.isEmpty
              ? Panel(
                  children: [
                    StateMessage(
                      icon: Icons.local_drink_outlined,
                      title: 'لا مشروبات في البنك بعد',
                      body:
                          'أضف المشروب مرة واحدة إلى البنك لتختاره في كل خطة.',
                      action: AppButton.secondary(
                        label: 'إضافة مشروب',
                        icon: Icons.add,
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const DrinkFormScreen(),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : Panel(
                  children: [
                    for (final d in drinks)
                      CheckRow(
                        key: ValueKey(d.id),
                        label: d.name,
                        subtitle: d.timing,
                        value: selected.contains(d.id),
                        onChanged: (v) => _toggle(context, ref, d.id, v),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------- supplements

/// Supplements with this patient's dose and timing.
class PlanSupplementsTab extends ConsumerWidget {
  const PlanSupplementsTab({super.key, required this.planId});

  final String planId;

  Future<void> _edit(BuildContext context, {PlanSupplement? existing}) async {
    final saved = await showEditorSheet<bool>(
      context,
      builder: (_) => _SupplementSheet(planId: planId, existing: existing),
    );
    if (saved == true && context.mounted) {
      showFeedback(
        context,
        existing == null ? 'أُضيف المكمّل.' : 'حُفظ المكمّل.',
      );
    }
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    PlanSupplement s,
    String name,
  ) async {
    final notifier = ref.read(planDetailProvider(planId).notifier);
    final ok = await runWithFeedback(
      context,
      () => notifier.removeSupplement(s.id),
      failure: UiStrings.deleteFailed,
    );
    if (!ok || !context.mounted) return;
    showFeedback(
      context,
      'أُزيل $name من الخطة.',
      actionLabel: UiStrings.undo,
      onAction: () => notifier.addSupplement(
        PlanSupplement(
          id: '',
          planId: s.planId,
          supplementId: s.supplementId,
          dose: s.dose,
          timing: s.timing,
          notes: s.notes,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final supplements = ref.watch(
      planDetailProvider(
        planId,
      ).select((s) => s.valueOrNull?.supplements ?? const <PlanSupplement>[]),
    );
    final bank =
        ref.watch(supplementListProvider).valueOrNull ?? const <Supplement>[];
    String nameOf(PlanSupplement s) =>
        bank.where((b) => b.id == s.supplementId).firstOrNull?.name ?? 'مكمّل';

    final add = AppButton.secondary(
      label: 'إضافة مكمّل',
      icon: Icons.add,
      onPressed: () => _edit(context),
    );

    return _TabBody(
      children: [
        if (supplements.isNotEmpty)
          Padding(
            padding: EdgeInsetsDirectional.only(bottom: context.metrics.s3),
            child: context.textIsLarge
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: context.metrics.s3,
                    children: [const _Hint(_supplementsHint), add],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Expanded(child: _Hint(_supplementsHint)),
                      SizedBox(width: context.metrics.s3),
                      add,
                    ],
                  ),
          ),
        if (supplements.isEmpty)
          Panel(
            children: [
              StateMessage(
                icon: Icons.medication_outlined,
                title: 'لا مكملات في هذه الخطة',
                body: 'أضف مكمّلًا من البنك وعدّل جرعته لهذه الحالة.',
                action: AppButton.secondary(
                  label: 'إضافة مكمّل',
                  icon: Icons.add,
                  onPressed: () => _edit(context),
                ),
              ),
            ],
          )
        else
          Panel(
            children: [
              for (final s in supplements)
                AppListRow(
                  key: ValueKey(s.id),
                  title: nameOf(s),
                  subtitle: [
                    if (s.dose?.isNotEmpty == true) s.dose!,
                    if (s.timing?.isNotEmpty == true) s.timing!,
                  ].join(' · '),
                  showChevron: false,
                  onTap: () => _edit(context, existing: s),
                  menu: RowMenu(
                    tooltip: 'خيارات ${nameOf(s)}',
                    items: [
                      RowMenuItem(
                        label: 'تعديل المكمّل',
                        icon: Icons.edit_outlined,
                        onSelected: () => _edit(context, existing: s),
                      ),
                      RowMenuItem(
                        label: 'إزالة من الخطة',
                        icon: Icons.remove_circle_outline,
                        destructive: true,
                        onSelected: () => _remove(context, ref, s, nameOf(s)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _SupplementSheet extends ConsumerStatefulWidget {
  const _SupplementSheet({required this.planId, this.existing});

  final String planId;
  final PlanSupplement? existing;

  @override
  ConsumerState<_SupplementSheet> createState() => _SupplementSheetState();
}

class _SupplementSheetState extends ConsumerState<_SupplementSheet> {
  final _form = AppFormController();
  late String? _supplementId = widget.existing?.supplementId;
  late final _dose = TextEditingController(text: widget.existing?.dose ?? '');
  late final _timing = TextEditingController(
    text: widget.existing?.timing ?? '',
  );
  late final _notes = TextEditingController(text: widget.existing?.notes ?? '');

  @override
  void dispose() {
    _form.dispose();
    _dose.dispose();
    _timing.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _choose(Supplement? s) {
    setState(() => _supplementId = s?.id);
    if (s == null) return;
    // The bank's defaults fill whatever has not been typed yet.
    if (_dose.text.trim().isEmpty) _dose.text = s.defaultDose ?? '';
    if (_timing.text.trim().isEmpty) _timing.text = s.defaultTiming ?? '';
    if (_notes.text.trim().isEmpty) _notes.text = s.defaultNotes ?? '';
  }

  String? _clean(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<Object?> _save() async {
    final notifier = ref.read(planDetailProvider(widget.planId).notifier);
    final value = PlanSupplement(
      id: widget.existing?.id ?? '',
      planId: widget.planId,
      supplementId: _supplementId,
      dose: _clean(_dose),
      timing: _clean(_timing),
      notes: _clean(_notes),
    );
    final ok = await runWithFeedback(
      context,
      () => widget.existing == null
          ? notifier.addSupplement(value)
          : notifier.updateSupplement(value),
    );
    return ok ? true : null;
  }

  @override
  Widget build(BuildContext context) {
    final bank = ref.watch(supplementListProvider);
    return EditorSheet(
      title: widget.existing == null ? 'إضافة مكمّل' : 'تعديل المكمّل',
      submitLabel: widget.existing == null ? 'إضافة المكمّل' : 'حفظ المكمّل',
      controller: _form,
      onSubmit: _save,
      children: [
        bank.when(
          skipLoadingOnRefresh: true,
          loading: () => const _LoadingPanel(count: 2),
          error: (e, _) => Panel(
            children: [
              ErrorMessage(
                error: e,
                onRetry: () => ref.invalidate(supplementListProvider),
              ),
            ],
          ),
          data: (all) => all.isEmpty
              ? const Panel(
                  children: [
                    StateMessage(
                      title: 'بنك المكملات فارغ',
                      body:
                          'أضف المكملات التي تصفها عادة إلى بنك المكملات من قسم البنوك، ثم اخترها هنا.',
                    ),
                  ],
                )
              : AppDropdown<String>(
                  label: 'المكمّل',
                  required: true,
                  hint: 'اختيار من البنك',
                  value: _supplementId,
                  items: [for (final s in all) (s.id, s.name)],
                  onChanged: (id) =>
                      _choose(all.where((s) => s.id == id).firstOrNull),
                ),
        ),
        AppTextField(
          label: 'الجرعة',
          controller: _dose,
          hint: 'مثال: 1000 وحدة',
          textInputAction: TextInputAction.next,
        ),
        AppTextField(
          label: 'التوقيت',
          controller: _timing,
          hint: 'مثال: بعد الفطور',
          textInputAction: TextInputAction.next,
        ),
        AppTextField(
          label: 'ملاحظات',
          controller: _notes,
          maxLines: 3,
          minLines: 2,
          keyboardType: TextInputType.multiline,
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ food lists

/// Which allowed and forbidden items this plan prints. Nothing chosen means
/// that page is left out of the PDF.
class PlanFoodListsTab extends ConsumerStatefulWidget {
  const PlanFoodListsTab({super.key, required this.planId});

  final String planId;

  @override
  ConsumerState<PlanFoodListsTab> createState() => _PlanFoodListsTabState();
}

class _PlanFoodListsTabState extends ConsumerState<PlanFoodListsTab> {
  FoodListType _type = FoodListType.allowed;

  Future<void> _save(List<String> next, List<String> idsOfType) =>
      runWithFeedback(
        context,
        () => ref
            .read(planDetailProvider(widget.planId).notifier)
            .setFoodLists(selected: next, allIdsOfType: idsOfType),
      );

  @override
  Widget build(BuildContext context) {
    final chosen = ref.watch(
      planDetailProvider(
        widget.planId,
      ).select((s) => s.valueOrNull?.foodListIds ?? const <String>[]),
    );
    final bank = ref.watch(foodListProvider);
    final m = context.metrics;
    final allowed = _type == FoodListType.allowed;
    final pageName = allowed ? 'المسموح' : 'الممنوع';
    int chosenOf(FoodListType t) => (bank.valueOrNull ?? const <FoodListItem>[])
        .where((i) => i.listType == t && chosen.contains(i.id))
        .length;

    return _TabBody(
      children: [
        AppSegmented<FoodListType>(
          expand: true,
          segments: [
            (FoodListType.allowed, 'مسموح (${chosenOf(FoodListType.allowed)})'),
            (
              FoodListType.forbidden,
              'ممنوع (${chosenOf(FoodListType.forbidden)})',
            ),
          ],
          selected: _type,
          onChanged: (t) => setState(() => _type = t),
        ),
        SizedBox(height: m.s4),
        bank.when(
          skipLoadingOnRefresh: true,
          loading: () => const _LoadingPanel(count: 4),
          error: (e, _) => Panel(
            children: [
              ErrorMessage(
                error: e,
                onRetry: () => ref.invalidate(foodListProvider),
              ),
            ],
          ),
          data: (all) {
            final items = all.where((i) => i.listType == _type).toList();
            if (items.isEmpty) {
              return Panel(
                children: [
                  StateMessage(
                    icon: allowed ? Icons.check_circle_outline : Icons.block,
                    title:
                        'لا أصناف ${allowed ? 'مسموحة' : 'ممنوعة'} في البنك بعد',
                    body:
                        'أضف الأصناف مرة واحدة إلى قائمة المسموح والممنوع لتختارها في كل خطة.',
                    action: AppButton.secondary(
                      label: 'فتح قائمة الأصناف',
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const FoodListsScreen(),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }
            final ids = [for (final i in items) i.id];
            final selected = chosen.where(ids.contains).toList();
            final byCategory = <String, List<FoodListItem>>{};
            for (final item in items) {
              byCategory.putIfAbsent(item.category, () => []).add(item);
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Hint(
                  selected.isEmpty
                      ? 'لم يُختر أي صنف، فلن تظهر صفحة $pageName في ملف الخطة.'
                      : 'المختار ${selected.length} من ${items.length}. تظهر في صفحة $pageName من ملف الخطة.',
                  icon: selected.isEmpty ? Icons.info_outline : null,
                ),
                Wrap(
                  spacing: m.s2,
                  children: [
                    if (selected.length < items.length)
                      AppButton.ghost(
                        label: 'تحديد الكل',
                        onPressed: () => _save(ids, ids),
                      ),
                    if (selected.isNotEmpty)
                      AppButton.ghost(
                        label: 'إلغاء التحديد',
                        onPressed: () => _save(const [], ids),
                      ),
                  ],
                ),
                for (final entry in byCategory.entries) ...[
                  SectionHeader(title: entry.key, top: m.s4),
                  Panel(
                    children: [
                      for (final item in entry.value)
                        CheckRow(
                          key: ValueKey(item.id),
                          label: item.item,
                          value: selected.contains(item.id),
                          onChanged: (on) {
                            final latest =
                                ref
                                    .read(planDetailProvider(widget.planId))
                                    .valueOrNull
                                    ?.foodListIds
                                    .where(ids.contains)
                                    .toList() ??
                                selected;
                            _save(
                              on
                                  ? {...latest, item.id}.toList()
                                  : latest.where((x) => x != item.id).toList(),
                              ids,
                            );
                          },
                        ),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

// --------------------------------------------------------- closing message

/// Where the last page's message comes from.
enum _ClosingSource { standard, bank, custom }

/// The message on the PDF's last page: the built-in line, a saved tip, or
/// the dietitian's own words. Every choice saves itself.
class PlanClosingTab extends ConsumerStatefulWidget {
  const PlanClosingTab({super.key, required this.planId});

  final String planId;

  @override
  ConsumerState<PlanClosingTab> createState() => _PlanClosingTabState();
}

enum _SaveStatus { idle, saving, saved }

class _PlanClosingTabState extends ConsumerState<PlanClosingTab> {
  _ClosingSource? _source;
  final _custom = TextEditingController();
  final _customFocus = FocusNode();
  Timer? _debounce;
  _SaveStatus _status = _SaveStatus.idle;

  @override
  void initState() {
    super.initState();
    _customFocus.addListener(() {
      if (!_customFocus.hasFocus) _flush();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _customFocus.dispose();
    _custom.dispose();
    super.dispose();
  }

  Future<void> _save(String? message) async {
    setState(() => _status = _SaveStatus.saving);
    final ok = await runWithFeedback(
      context,
      () => ref
          .read(planDetailProvider(widget.planId).notifier)
          .updateClosingMessage(message),
    );
    if (mounted) {
      setState(() => _status = ok ? _SaveStatus.saved : _SaveStatus.idle);
    }
  }

  void _onTyping(String _) {
    _debounce?.cancel();
    _debounce = Timer(context.motion.long * 3, _flush);
  }

  void _flush() {
    _debounce?.cancel();
    if (_source != _ClosingSource.custom) return;
    final text = _custom.text.trim();
    final current = ref
        .read(planDetailProvider(widget.planId))
        .valueOrNull
        ?.plan
        .closingMessage;
    if ((text.isEmpty ? null : text) == current) return;
    _save(text.isEmpty ? null : text);
  }

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(
      planDetailProvider(
        widget.planId,
      ).select((s) => s.valueOrNull?.plan.closingMessage),
    );
    final tipsValue = ref.watch(tipListProvider);
    final tips = tipsValue.valueOrNull ?? const <Tip>[];
    final isDefault = current == null || current.trim().isEmpty;
    final source =
        _source ??
        (isDefault
            ? _ClosingSource.standard
            : tips.any((t) => t.text == current)
            ? _ClosingSource.bank
            : _ClosingSource.custom);
    if (source == _ClosingSource.custom && _custom.text.isEmpty && !isDefault) {
      _custom.text = current;
    }

    return _TabBody(
      children: [
        const _Hint('تظهر في آخر صفحة من ملف الخطة.'),
        RadioGroup<_ClosingSource>(
          groupValue: source,
          onChanged: (v) {
            if (v == null) return;
            setState(() => _source = v);
            // Choosing the built-in line is itself the change; the other two
            // need a tip or some text first.
            if (v == _ClosingSource.standard && !isDefault) _save(null);
          },
          child: Panel(
            children: [
              const RadioRow(
                value: _ClosingSource.standard,
                label: 'الرسالة الافتراضية',
                subtitle: 'كل خطوة تقرّبك من هدفك',
              ),
              RadioRow(
                value: _ClosingSource.bank,
                label: 'من بنك النصائح',
                subtitle: tipsValue.isLoading && !tipsValue.hasValue
                    ? UiStrings.loading
                    : tips.isEmpty
                    ? 'لا نصائح في البنك بعد'
                    : _tipsAvailable(tips.length),
              ),
              const RadioRow(
                value: _ClosingSource.custom,
                label: 'رسالة مخصصة',
              ),
            ],
          ),
        ),
        if (source == _ClosingSource.bank) ...[
          const SectionHeader(title: 'النصائح'),
          tipsValue.when(
            skipLoadingOnRefresh: true,
            loading: () => const _LoadingPanel(),
            error: (e, _) => Panel(
              children: [
                ErrorMessage(
                  error: e,
                  onRetry: () => ref.invalidate(tipListProvider),
                ),
              ],
            ),
            data: (tips) => tips.isEmpty
                ? const Panel(
                    children: [
                      StateMessage(
                        title: 'لا نصائح في البنك بعد',
                        body:
                            'أضف النصائح التي تختم بها خططك إلى بنك النصائح من قسم البنوك.',
                      ),
                    ],
                  )
                : RadioGroup<String>(
                    groupValue: current,
                    onChanged: (text) => _save(text),
                    child: Panel(
                      children: [
                        for (final t in tips)
                          RadioRow<String>(
                            value: t.text,
                            label: t.text,
                            subtitle: t.category.labelAr,
                          ),
                      ],
                    ),
                  ),
          ),
        ],
        if (source == _ClosingSource.custom) ...[
          SizedBox(height: context.metrics.s6),
          AppTextField(
            label: 'نص الرسالة الختامية',
            controller: _custom,
            focusNode: _customFocus,
            showOptional: false,
            maxLines: 4,
            minLines: 2,
            keyboardType: TextInputType.multiline,
            helper: switch (_status) {
              _SaveStatus.saving => 'جارٍ الحفظ…',
              _SaveStatus.saved => 'حُفظت.',
              _SaveStatus.idle => 'تُحفظ تلقائيًا أثناء الكتابة.',
            },
            onChanged: _onTyping,
          ),
        ],
      ],
    );
  }
}

/// "نصيحة واحدة متاحة", "نصيحتان متاحتان", "3 نصائح متاحة", "12 نصيحة متاحة".
String _tipsAvailable(int n) => switch (n) {
  1 => 'نصيحة واحدة متاحة',
  2 => 'نصيحتان متاحتان',
  >= 3 && <= 10 => '$n نصائح متاحة',
  _ => '$n نصيحة متاحة',
};
