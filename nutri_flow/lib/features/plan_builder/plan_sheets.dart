import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/food_list_item.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_day.dart';
import 'package:nutri_flow/core/models/plan_meal.dart';
import 'package:nutri_flow/core/models/plan_supplement.dart';
import 'package:nutri_flow/data/providers/drink_supplement_providers.dart';
import 'package:nutri_flow/data/providers/food_list_providers.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/data/providers/tips_providers.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/haptics.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// The heading printed at the top of one day.
Future<void> showDayMessageSheet(
  BuildContext context, {
  required String planId,
  required PlanDay day,
}) => showInkSheet<void>(
  context,
  builder: (_) => _DayMessageSheet(planId: planId, day: day),
);

class _DayMessageSheet extends ConsumerStatefulWidget {
  const _DayMessageSheet({required this.planId, required this.day});
  final String planId;
  final PlanDay day;
  @override
  ConsumerState<_DayMessageSheet> createState() => _DayMessageSheetState();
}

class _DayMessageSheetState extends ConsumerState<_DayMessageSheet> {
  late final _text = TextEditingController(
    text: widget.day.motivationalText ?? '',
  );
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save(String? value) async {
    setState(() => _busy = true);
    final ok = await runInk(
      context,
      () => ref
          .read(planDetailProvider(widget.planId).notifier)
          .setDayMotivationalText(widget.day.id, value),
      failure: 'تعذّر حفظ الرسالة.',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    final messages = ref.watch(motivationalMessageListProvider);
    final value = _text.text.trim();
    return InkSheetScaffold(
      title: 'رسالة اليوم ${widget.day.dayNumber}',
      subtitle: 'تُطبع عنوانًا لهذا اليوم في ملف الخطة.',
      primary: InkButton(
        label: 'حفظ الرسالة',
        expand: true,
        busy: _busy,
        onPressed: () =>
            launchInk(context, () => _save(value.isEmpty ? null : value)),
      ),
      secondary: (widget.day.motivationalText ?? '').isEmpty
          ? null
          : InkButton.secondary(
              label: 'إزالة',
              onPressed: () => launchInk(context, () => _save(null)),
            ),
      children: [
        InkField(
          label: 'النص',
          controller: _text,
          minLines: 2,
          maxLines: 4,
          hint: 'اكتب رسالة، أو اختر من البنك أدناه',
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: InkSpace.s5),
        Text('من بنك الرسائل', style: t.captionStrong),
        const SizedBox(height: InkSpace.s2),
        switch (messages) {
          AsyncData(:final value) when value.isEmpty => Text(
            'لا رسائل في البنك بعد.',
            style: t.body.copyWith(color: c.inkMuted),
          ),
          AsyncData(:final value) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final m in value)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    bottom: InkSpace.s2,
                  ),
                  child: InkTile.card(
                    tone: m.text == _text.text
                        ? InkTileTone.selected
                        : InkTileTone.sunken,
                    padding: const EdgeInsetsDirectional.all(InkSpace.s3),
                    onTap: () => setState(() => _text.text = m.text),
                    semanticLabel: m.text,
                    child: Text(
                      m.text,
                      style: t.body.copyWith(
                        color: m.text == _text.text ? c.onSelected : c.ink,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          AsyncError(:final error) => InkErrorInline(
            title: 'تعذّر تحميل الرسائل',
            error: error,
            onRetry: () => ref.invalidate(motivationalMessageListProvider),
          ),
          _ => const Skeleton(height: 48),
        },
      ],
    );
  }
}

/// Helper drinks printed on the plan's drinks page.
Future<void> showDrinksSheet(BuildContext context, {required String planId}) =>
    showInkSheet<void>(context, builder: (_) => _DrinksSheet(planId: planId));

class _DrinksSheet extends ConsumerStatefulWidget {
  const _DrinksSheet({required this.planId});
  final String planId;
  @override
  ConsumerState<_DrinksSheet> createState() => _DrinksSheetState();
}

class _DrinksSheetState extends ConsumerState<_DrinksSheet> {
  /// The plan's drinks as ticked here; null until the plan has loaded, so
  /// a sheet opened early never starts from (and saves) an empty choice.
  Set<String>? _chosen;
  bool _busy = false;

  Future<void> _save(Set<String> chosen) async {
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    final ok = await runInk(
      context,
      () => ref
          .read(planDetailProvider(widget.planId).notifier)
          .setDrinks(chosen.toList()),
      failure: 'تعذّر الحفظ.',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    final plan = ref.watch(planDetailProvider(widget.planId)).valueOrNull;
    if (plan != null) _chosen ??= {...plan.drinkIds};
    final drinks = ref.watch(helperDrinkListProvider);
    // A drink deleted from the bank since cannot be unticked here (it is
    // not listed) and cannot be saved (the database refuses it): left out.
    final known = drinks.valueOrNull?.map((d) => d.id).toSet();
    final chosen = known == null ? _chosen : _chosen?.intersection(known);
    return InkSheetScaffold(
      title: 'المشروبات المساعدة',
      subtitle: 'تظهر بتوقيتها في صفحة المشروبات من ملف الخطة.',
      primary: InkButton(
        label: 'حفظ (${chosen?.length ?? 0})',
        expand: true,
        busy: _busy,
        onPressed: chosen == null
            ? null
            : () => launchInk(context, () => _save(chosen)),
      ),
      children: [
        if (chosen == null)
          const Skeleton(height: 120)
        else
          switch (drinks) {
            AsyncData(:final value) when value.isEmpty => Text(
              'لا مشروبات في البنك بعد. أضفها من مكتبة المشروبات.',
              style: t.body.copyWith(color: c.inkMuted),
            ),
            AsyncData(:final value) => InkGroup(
              children: [
                for (final d in value)
                  CheckboxListTile(
                    value: chosen.contains(d.id),
                    onChanged: (v) => setState(
                      () => (v ?? false)
                          ? _chosen?.add(d.id)
                          : _chosen?.remove(d.id),
                    ),
                    title: Text(d.name, style: t.bodyStrong),
                    subtitle: d.timing == null
                        ? null
                        : Text(
                            d.timing!,
                            style: t.caption.copyWith(color: c.inkMuted),
                          ),
                  ),
              ],
            ),
            AsyncError(:final error) => InkErrorInline(
              title: 'تعذّر تحميل المشروبات',
              error: error,
              onRetry: () => ref.invalidate(helperDrinkListProvider),
            ),
            _ => const Skeleton(height: 120),
          },
      ],
    );
  }
}

/// This plan's supplements: list, add, edit, remove (with undo).
Future<void> showSupplementsSheet(
  BuildContext context, {
  required String planId,
}) => showInkSheet<void>(
  context,
  builder: (_) => _SupplementsSheet(planId: planId),
);

class _SupplementsSheet extends ConsumerWidget {
  const _SupplementsSheet({required this.planId});
  final String planId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.type;
    final c = context.ink;
    final plan = ref.watch(planDetailProvider(planId)).valueOrNull;
    final bank = ref.watch(supplementListProvider).valueOrNull ?? const [];
    final list = plan?.supplements ?? const <PlanSupplement>[];
    String nameOf(PlanSupplement s) =>
        bank.where((b) => b.id == s.supplementId).firstOrNull?.name ?? 'مكمّل';

    return InkSheetScaffold(
      title: 'المكملات',
      subtitle: 'تظهر في ملف الخطة بالجرعة والتوقيت المكتوبين هنا.',
      primary: InkButton(
        label: 'إضافة مكمّل',
        icon: InkIcons.plus,
        expand: true,
        onPressed: () =>
            launchInk(context, () => _editSupplement(context, planId: planId)),
      ),
      children: [
        if (list.isEmpty)
          Text('لا مكملات في هذه الخطة.', style: t.section)
        else
          InkGroup(
            children: [
              for (final s in list)
                InkRow(
                  title: nameOf(s),
                  subtitle: [
                    s.dose,
                    s.timing,
                    s.notes,
                  ].where((x) => x != null && x.trim().isNotEmpty).join(' · '),
                  onTap: () => launchInk(
                    context,
                    () => _editSupplement(context, planId: planId, existing: s),
                  ),
                  trailing: InkIconButton(
                    icon: InkIcons.trash,
                    tooltip: 'إزالة ${nameOf(s)}',
                    color: c.dangerText,
                    onPressed: () {
                      final notifier = ref.read(
                        planDetailProvider(planId).notifier,
                      );
                      launchInk(
                        context,
                        () => runInk(
                          context,
                          () => notifier.removeSupplement(s.id),
                          success: 'أُزيل ${nameOf(s)}.',
                          failure: 'تعذّرت الإزالة.',
                          onUndo: () => notifier.addSupplement(s),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

Future<void> _editSupplement(
  BuildContext context, {
  required String planId,
  PlanSupplement? existing,
}) => showInkSheet<void>(
  context,
  builder: (_) => _SupplementForm(planId: planId, existing: existing),
);

class _SupplementForm extends ConsumerStatefulWidget {
  const _SupplementForm({required this.planId, this.existing});
  final String planId;
  final PlanSupplement? existing;
  @override
  ConsumerState<_SupplementForm> createState() => _SupplementFormState();
}

class _SupplementFormState extends ConsumerState<_SupplementForm> {
  late String? _id = widget.existing?.supplementId;
  late final _dose = TextEditingController(text: widget.existing?.dose ?? '');
  late final _timing = TextEditingController(
    text: widget.existing?.timing ?? '',
  );
  late final _notes = TextEditingController(text: widget.existing?.notes ?? '');
  bool _busy = false;
  bool _missing = false;

  @override
  void dispose() {
    _dose.dispose();
    _timing.dispose();
    _notes.dispose();
    super.dispose();
  }

  String? _v(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (_id == null) {
      setState(() => _missing = true);
      return;
    }
    setState(() => _busy = true);
    final notifier = ref.read(planDetailProvider(widget.planId).notifier);
    final value = PlanSupplement(
      id: widget.existing?.id ?? '',
      planId: widget.planId,
      supplementId: _id,
      dose: _v(_dose),
      timing: _v(_timing),
      notes: _v(_notes),
    );
    final nav = Navigator.of(context);
    final ok = await runInk(
      context,
      () => widget.existing == null
          ? notifier.addSupplement(value)
          : notifier.updateSupplement(value),
      failure: 'تعذّر حفظ المكمّل.',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    final bank = ref.watch(supplementListProvider);
    return InkSheetScaffold(
      title: widget.existing == null ? 'إضافة مكمّل' : 'تعديل المكمّل',
      primary: InkButton(
        label: widget.existing == null ? 'إضافة المكمّل' : 'حفظ المكمّل',
        expand: true,
        busy: _busy,
        onPressed: () => launchInk(context, _save),
      ),
      children: [
        Text.rich(
          TextSpan(
            text: 'المكمّل',
            children: [
              TextSpan(
                text: '  مطلوب',
                style: t.caption.copyWith(color: c.inkMuted),
              ),
            ],
          ),
          style: t.captionStrong,
        ),
        const SizedBox(height: InkSpace.s2),
        switch (bank) {
          AsyncData(:final value) when value.isEmpty => Text(
            'بنك المكملات فارغ. أضف المكملات من المكتبة أولًا.',
            style: t.body.copyWith(color: c.inkMuted),
          ),
          AsyncData(:final value) => Wrap(
            spacing: InkSpace.s2,
            runSpacing: InkSpace.s2,
            children: [
              for (final s in value)
                InkChip(
                  label: s.name,
                  selected: _id == s.id,
                  onTap: () => setState(() {
                    _id = s.id;
                    _missing = false;
                    // A new pick brings the bank's defaults with it.
                    if (_dose.text.isEmpty) _dose.text = s.defaultDose ?? '';
                    if (_timing.text.isEmpty) {
                      _timing.text = s.defaultTiming ?? '';
                    }
                    if (_notes.text.isEmpty) _notes.text = s.defaultNotes ?? '';
                  }),
                ),
            ],
          ),
          AsyncError(:final error) => InkErrorInline(
            title: 'تعذّر تحميل المكملات',
            error: error,
            onRetry: () => ref.invalidate(supplementListProvider),
          ),
          _ => const Skeleton(height: 40),
        },
        if (_missing)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: InkSpace.s2),
            child: Text(
              'اختر مكمّلًا من البنك.',
              style: t.caption.copyWith(color: c.dangerText),
            ),
          ),
        const SizedBox(height: InkSpace.s5),
        InkField(label: 'الجرعة', controller: _dose, hint: 'مثال: 1000 وحدة'),
        const SizedBox(height: InkSpace.s4),
        InkField(
          label: 'التوقيت',
          controller: _timing,
          hint: 'مثال: بعد الفطور',
        ),
        const SizedBox(height: InkSpace.s4),
        InkField(
          label: 'ملاحظات',
          controller: _notes,
          minLines: 2,
          maxLines: 3,
        ),
      ],
    );
  }
}

/// Which allowed and forbidden items this plan prints.
Future<void> showFoodListsSheet(
  BuildContext context, {
  required String planId,
}) => showInkSheet<void>(
  context,
  fullHeight: true,
  builder: (_) => _FoodListsSheet(planId: planId),
);

class _FoodListsSheet extends ConsumerStatefulWidget {
  const _FoodListsSheet({required this.planId});
  final String planId;
  @override
  ConsumerState<_FoodListsSheet> createState() => _FoodListsSheetState();
}

class _FoodListsSheetState extends ConsumerState<_FoodListsSheet> {
  FoodListType _type = FoodListType.allowed;

  /// The plan's items as ticked here; null until the plan has loaded, so
  /// a sheet opened early never starts from (and saves) an empty choice.
  Set<String>? _chosen;
  bool _busy = false;

  /// Saves both tabs at once: the counts on the segments say both hold
  /// pending ticks, so saving only the open tab would drop the other's.
  Future<void> _save(List<FoodListItem> items, Set<String> chosen) async {
    setState(() => _busy = true);
    final ok = await runInk(
      context,
      () => ref
          .read(planDetailProvider(widget.planId).notifier)
          .setFoodLists(
            selected: [
              for (final i in items)
                if (chosen.contains(i.id)) i.id,
            ],
            allIds: [for (final i in items) i.id],
          ),
      success: 'حُفظت قائمتا المسموح والممنوع.',
      failure: 'تعذّر الحفظ.',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final plan = ref.watch(planDetailProvider(widget.planId)).valueOrNull;
    if (plan != null) _chosen ??= {...plan.foodListIds};
    final chosen = _chosen ?? const <String>{};
    final all = ref.watch(foodListProvider);
    final items = [
      for (final i in all.valueOrNull ?? const <FoodListItem>[])
        if (i.listType == _type) i,
    ];
    final byCategory = <String, List<FoodListItem>>{};
    for (final i in items) {
      byCategory.putIfAbsent(i.category, () => []).add(i);
    }
    final chosenHere = items.where((i) => chosen.contains(i.id)).length;
    final pageName = _type == FoodListType.allowed ? 'المسموح' : 'الممنوع';
    final ready = _chosen != null && all.hasValue;
    final bank = all.valueOrNull ?? const <FoodListItem>[];
    int chosenOf(FoodListType type) =>
        bank.where((i) => i.listType == type && chosen.contains(i.id)).length;
    final chosenTotal = bank.where((i) => chosen.contains(i.id)).length;

    return InkSheetScaffold(
      title: 'المسموح والممنوع',
      primary: InkButton(
        label: 'حفظ ($chosenTotal)',
        expand: true,
        busy: _busy,
        onPressed: ready
            ? () => launchInk(context, () => _save(bank, chosen))
            : null,
      ),
      children: [
        InkSegmented<FoodListType>(
          segments: [
            for (final type in FoodListType.values)
              (type, '${type.label(l10n)} (${chosenOf(type)})'),
          ],
          selected: _type,
          onChanged: (v) => setState(() => _type = v),
        ),
        const SizedBox(height: InkSpace.s3),
        Text(
          chosenHere == 0
              ? 'لم يُختر شيء، فلن تظهر صفحة $pageName في الملف.'
              : 'المختار $chosenHere من ${items.length}.',
          style: t.caption.copyWith(color: c.inkMuted),
        ),
        if (ready && items.isNotEmpty)
          Wrap(
            children: [
              InkButton.ghost(
                label: 'تحديد الكل',
                compact: true,
                onPressed: () =>
                    setState(() => chosen.addAll(items.map((i) => i.id))),
              ),
              InkButton.ghost(
                label: 'إلغاء التحديد',
                compact: true,
                onPressed: () =>
                    setState(() => chosen.removeAll(items.map((i) => i.id))),
              ),
            ],
          ),
        const SizedBox(height: InkSpace.s2),
        if (all.hasError)
          InkErrorInline(
            title: 'تعذّر تحميل القوائم',
            error: all.error!,
            onRetry: () => ref.invalidate(foodListProvider),
          )
        else if (!ready)
          const Skeleton(height: 160)
        else if (items.isEmpty)
          Text(
            'لا أصناف ${_type == FoodListType.allowed ? 'مسموحة' : 'ممنوعة'} '
            'في المكتبة بعد.',
            style: t.body.copyWith(color: c.inkMuted),
          )
        else
          for (final entry in byCategory.entries) ...[
            InkSectionHeader(entry.key, top: InkSpace.s4, bottom: InkSpace.s2),
            InkGroup(
              children: [
                for (final i in entry.value)
                  CheckboxListTile(
                    value: chosen.contains(i.id),
                    onChanged: (v) => setState(
                      () =>
                          (v ?? false) ? chosen.add(i.id) : chosen.remove(i.id),
                    ),
                    title: Text(i.item, style: t.body),
                  ),
              ],
            ),
          ],
      ],
    );
  }
}

enum _ClosingSource { standard, tip, custom }

/// The message on the PDF's last page.
Future<void> showClosingSheet(BuildContext context, {required Plan plan}) =>
    showInkSheet<void>(context, builder: (_) => _ClosingSheet(plan: plan));

class _ClosingSheet extends ConsumerStatefulWidget {
  const _ClosingSheet({required this.plan});
  final Plan plan;
  @override
  ConsumerState<_ClosingSheet> createState() => _ClosingSheetState();
}

class _ClosingSheetState extends ConsumerState<_ClosingSheet> {
  static const _default = 'كل خطوة تقرّبك من هدفك';
  late _ClosingSource _source;
  late final _custom = TextEditingController();
  String? _tip;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final m = widget.plan.closingMessage;
    _source = m == null ? _ClosingSource.standard : _ClosingSource.custom;
    _custom.text = m ?? '';
  }

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  Future<void> _save(String? value) async {
    setState(() => _busy = true);
    final ok = await runInk(
      context,
      () => ref
          .read(planDetailProvider(widget.plan.id).notifier)
          .updateClosingMessage(value),
      failure: 'تعذّر الحفظ.',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final tips = ref.watch(tipListProvider);
    // A saved message that matches a tip shows as that tip.
    if (_tip == null && _source == _ClosingSource.custom) {
      final match = tips.valueOrNull
          ?.where((x) => x.text == widget.plan.closingMessage)
          .firstOrNull;
      if (match != null) {
        _tip = match.text;
        _source = _ClosingSource.tip;
      }
    }
    final value = switch (_source) {
      _ClosingSource.standard => null,
      _ClosingSource.tip => _tip,
      _ClosingSource.custom =>
        _custom.text.trim().isEmpty ? null : _custom.text.trim(),
    };
    return InkSheetScaffold(
      title: 'رسالة الختام',
      subtitle: 'تظهر في آخر صفحة من ملف الخطة.',
      primary: InkButton(
        label: 'حفظ الرسالة',
        expand: true,
        busy: _busy,
        onPressed: () => launchInk(context, () => _save(value)),
      ),
      children: [
        InkSegmented<_ClosingSource>(
          segments: const [
            (_ClosingSource.standard, 'الافتراضية'),
            (_ClosingSource.tip, 'من النصائح'),
            (_ClosingSource.custom, 'مخصصة'),
          ],
          selected: _source,
          onChanged: (v) => setState(() => _source = v),
        ),
        const SizedBox(height: InkSpace.s5),
        switch (_source) {
          _ClosingSource.standard => InkTile.card(
            tone: InkTileTone.sunken,
            child: Text('«$_default»', style: t.section),
          ),
          _ClosingSource.custom => InkField(
            label: 'نص الرسالة الختامية',
            controller: _custom,
            minLines: 3,
            maxLines: 6,
            onChanged: (_) => setState(() {}),
          ),
          _ClosingSource.tip => switch (tips) {
            AsyncData(:final value) when value.isEmpty => Text(
              'لا نصائح في البنك بعد.',
              style: t.body.copyWith(color: c.inkMuted),
            ),
            AsyncData(:final value) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final tip in value)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      bottom: InkSpace.s2,
                    ),
                    child: InkTile.card(
                      tone: _tip == tip.text
                          ? InkTileTone.selected
                          : InkTileTone.sunken,
                      padding: const EdgeInsetsDirectional.all(InkSpace.s3),
                      onTap: () => setState(() => _tip = tip.text),
                      semanticLabel: tip.text,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tip.category.label(l10n),
                            style: t.captionStrong.copyWith(
                              color: _tip == tip.text
                                  ? c.onSelected.withValues(alpha: 0.75)
                                  : c.inkMuted,
                            ),
                          ),
                          Text(
                            tip.text,
                            style: t.body.copyWith(
                              color: _tip == tip.text ? c.onSelected : c.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            AsyncError(:final error) => InkErrorInline(
              title: 'تعذّر تحميل النصائح',
              error: error,
              onRetry: () => ref.invalidate(tipListProvider),
            ),
            _ => const Skeleton(height: 80),
          },
        },
      ],
    );
  }
}

/// Copies another plan's days (meals and day messages) into this one, by
/// day number. Only offered while this plan has no meals.
Future<void> showTemplateSheet(
  BuildContext context, {
  required PlanDetailState target,
}) => showInkSheet<void>(
  context,
  fullHeight: true,
  builder: (_) => _TemplateSheet(target: target),
);

class _TemplateSheet extends ConsumerStatefulWidget {
  const _TemplateSheet({required this.target});
  final PlanDetailState target;
  @override
  ConsumerState<_TemplateSheet> createState() => _TemplateSheetState();
}

class _TemplateSheetState extends ConsumerState<_TemplateSheet> {
  String? _busyId;

  Future<void> _copy(Plan source) async {
    setState(() => _busyId = source.id);
    final nav = Navigator.of(context);
    final ok = await runInk(
      context,
      () async {
        // Read fresh, not from a plan cached when it was last open.
        final notifier = ref.read(
          planDetailProvider(widget.target.plan.id).notifier,
        );
        final days = await ref
            .read(planRepositoryProvider)
            .fetchPlanDaysWithContent(source.id);
        await copyDays(notifier, from: days, to: widget.target.days);
      },
      success: 'نُسخت أيام خطة ${source.patientName}.',
      failure: 'تعذّر النسخ.',
    );
    if (!mounted) return;
    setState(() => _busyId = null);
    if (ok) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    // The newest page: copying starts from a recent plan, and the whole
    // history would be far more to load.
    final plans = ref.watch(templatePlansProvider);
    final others = [
      for (final p in plans.valueOrNull ?? const <Plan>[])
        if (p.id != widget.target.plan.id) p,
    ];
    return InkSheetScaffold(
      title: 'ابدأ من قالب',
      subtitle:
          'تُنسخ وجبات كل يوم ورسالته من خطة سابقة إلى اليوم المقابل هنا. '
          'تعدّل النسخة بحرية دون أن تتغير الخطة الأصلية.',
      children: [
        if (plans.isLoading && others.isEmpty)
          const Skeleton(height: 120)
        // A list that failed to load is not an empty one.
        else if (plans.hasError && others.isEmpty)
          InkErrorInline(
            title: 'تعذّر تحميل الخطط',
            error: plans.error!,
            onRetry: () => ref.invalidate(templatePlansProvider),
          )
        else if (others.isEmpty)
          Text('لا خطط سابقة لتنسخ منها.', style: t.section)
        else
          InkGroup(
            children: [
              for (final p in others)
                InkRow(
                  title: p.patientName,
                  subtitle: [
                    l10n.days(p.durationDays),
                    if (p.createdAt != null) l10n.dayMonth(p.createdAt!),
                  ].join(' · '),
                  onTap: _busyId == null
                      ? () => launchInk(context, () => _copy(p))
                      : null,
                  trailing: _busyId == p.id
                      ? SizedBox.square(
                          dimension: InkSpace.iconSmall,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: c.ink,
                          ),
                        )
                      : Text('نسخ', style: t.captionStrong),
                ),
            ],
          ),
      ],
    );
  }
}

/// Copies meals and messages day-for-day. Saves sequentially so the plan's
/// state stays consistent if a save fails halfway.
Future<void> copyDays(
  PlanDetailNotifier notifier, {
  required List<PlanDay> from,
  required List<PlanDay> to,
}) async {
  for (final target in to) {
    final source = from
        .where((d) => d.dayNumber == target.dayNumber)
        .firstOrNull;
    if (source == null) continue;
    final blocks = await notifier.matchBlocks(source, target);
    for (final m in source.meals) {
      await notifier.saveMeal(_cloneMeal(m, target.id, blocks[m.dayMealId]));
    }
    for (final f in source.foods) {
      await notifier.addFood(
        f.copyWith(
          planDayId: target.id,
          id: '',
          dayMealId: () => blocks[f.dayMealId],
        ),
      );
    }
    final msg = source.motivationalText;
    if (msg != null &&
        msg.trim().isNotEmpty &&
        target.motivationalText == null) {
      await notifier.setDayMotivationalText(target.id, msg);
    }
  }
  commitHaptic();
}

PlanMeal _cloneMeal(PlanMeal m, String dayId, String? block) => PlanMeal(
  id: 'new-${m.id}-$dayId',
  planDayId: dayId,
  mealType: m.mealType,
  recipeId: m.recipeId,
  customName: m.customName,
  customIngredients: m.customIngredients,
  customSteps: m.customSteps,
  customImageUrl: m.customImageUrl,
  sortOrder: m.sortOrder,
  dayMealId: block,
);

/// Copies one day's meals into another (the "repeat yesterday" shortcut).
Future<void> copyDay(
  PlanDetailNotifier notifier, {
  required PlanDay from,
  required PlanDay to,
}) async {
  final blocks = await notifier.matchBlocks(from, to);
  for (final m in from.meals) {
    await notifier.saveMeal(_cloneMeal(m, to.id, blocks[m.dayMealId]));
  }
  for (final f in from.foods) {
    await notifier.addFood(
      f.copyWith(
        planDayId: to.id,
        id: '',
        dayMealId: () => blocks[f.dayMealId],
      ),
    );
  }
}
