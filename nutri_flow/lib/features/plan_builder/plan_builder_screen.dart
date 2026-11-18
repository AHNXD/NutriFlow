import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/day_meal.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/plan_day.dart';
import 'package:nutri_flow/core/models/plan_meal.dart';
import 'package:nutri_flow/core/models/plan_timing.dart';
import 'package:nutri_flow/core/models/recipe.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/data/providers/drink_supplement_providers.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/data/providers/recipe_providers.dart';
import 'package:nutri_flow/features/plan_builder/food_picker_sheet.dart';
import 'package:nutri_flow/features/plan_builder/meal_sheet.dart';
import 'package:nutri_flow/features/plan_builder/plan_sheets.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/routing/routes.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/services/haptics.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/figures.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/list_editors.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// Pattern: Detail / Record, edited in place. One plan: its extras, a day
/// switcher, and the day as a vertical timeline of five meal blocks. Meals
/// drag to reorder within a block and to move between blocks; every drag
/// has a menu equivalent. The frosted bar pinned at the bottom fills as
/// the day fills.
class PlanBuilderScreen extends ConsumerStatefulWidget {
  const PlanBuilderScreen({required this.planId, super.key});

  final String planId;

  @override
  ConsumerState<PlanBuilderScreen> createState() => _PlanBuilderScreenState();
}

class _PlanBuilderScreenState extends ConsumerState<PlanBuilderScreen> {
  int _day = 0;

  /// Moves shown before the server confirms them, by meal id.
  final Map<String, PlanMeal> _pending = {};

  /// A day copy is running: its buttons wait, so a second tap cannot
  /// copy every meal twice.
  bool _copying = false;

  /// A snack is being added: a second tap waits for it (two at once
  /// would each save an order missing the other's block).
  bool _addingSnack = false;

  PlanDetailNotifier get _notifier =>
      ref.read(planDetailProvider(widget.planId).notifier);

  List<PlanMeal> _effective(PlanDay day) => [
    for (final m in day.meals) _pending[m.id] ?? m,
  ];

  /// The day's meals in order. Before the day_meals migration there are
  /// none stored: the five default slots stand in (ids `virtual:<type>`).
  List<DayMeal> _blocks(PlanDay day) => day.blocks.isNotEmpty
      ? day.orderedBlocks
      : [
          for (final (i, t) in defaultDayMealTypes.indexed)
            DayMeal(
              id: 'virtual:${t.value}',
              planDayId: day.id,
              mealType: t,
              position: i,
            ),
        ];

  /// A dish's block: its own, or (no block yet) the first of its type.
  bool _inBlock(PlanDay day, String? dayMealId, MealType type, DayMeal b) {
    if (dayMealId != null) return dayMealId == b.id;
    if (b.mealType != type) return false;
    return _blocks(day).firstWhere((x) => x.mealType == type).id == b.id;
  }

  static String? _realId(DayMeal b) =>
      b.id.startsWith('virtual:') ? null : b.id;

  List<PlanMeal> _blockMeals(PlanDay day, DayMeal block) {
    final list = [
      for (final m in _effective(day))
        if (_inBlock(day, m.dayMealId, m.mealType, block)) m,
    ];
    final order = {
      for (var i = 0; i < day.meals.length; i++) day.meals[i].id: i,
    };
    list.sort((a, b) {
      final s = a.sortOrder.compareTo(b.sortOrder);
      return s != 0 ? s : order[a.id]!.compareTo(order[b.id]!);
    });
    return list;
  }

  /// A block's bank foods in their saved order, as the PDF prints them
  /// (a food put back by Undo returns to its place, not the end).
  List<MealFoodItem> _blockFoods(PlanDay day, DayMeal block) {
    final indexed =
        [
          for (final (i, f) in day.foods.indexed)
            if (_inBlock(day, f.dayMealId, f.mealType, block)) (i, f),
        ]..sort((a, b) {
          final s = a.$2.sortOrder.compareTo(b.$2.sortOrder);
          return s != 0 ? s : a.$1.compareTo(b.$1);
        });
    return [for (final (_, f) in indexed) f];
  }

  /// Puts [meal] into [block], before [beforeId] (or last), renumbers
  /// that block, shows the result at once and saves the meals that changed.
  Future<void> _move(
    PlanDay day,
    PlanMeal meal,
    DayMeal block, {
    String? beforeId,
  }) async {
    final l10n = AppLocalizations.of(context);
    final slot = block.mealType;
    final blockId = _realId(block);
    final target = [
      for (final m in _blockMeals(day, block))
        if (m.id != meal.id) m,
    ];
    var at = beforeId == null
        ? target.length
        : target.indexWhere((m) => m.id == beforeId);
    if (at < 0) at = target.length;
    target.insert(at, meal);
    final changed = <PlanMeal>[
      for (var i = 0; i < target.length; i++)
        if (target[i].sortOrder != i ||
            target[i].mealType != slot ||
            target[i].dayMealId != blockId)
          _withPlace(target[i], slot, i, blockId),
    ];
    if (changed.isEmpty) return;
    setState(() {
      for (final m in changed) {
        _pending[m.id] = m;
      }
    });
    commitHaptic();
    _announce(
      'نُقلت إلى '
      '${dayMealLabels(_blocks(day), l10n)[block.id] ?? slot.label(l10n)}',
    );
    try {
      for (final m in changed) {
        await _notifier.saveMeal(m);
      }
    } on Exception catch (e, s) {
      debugLog('plan builder: move meal failed: $e\n$s');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر نقل الوجبة. ${describeError(e)}')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          for (final m in changed) {
            _pending.remove(m.id);
          }
        });
      }
    }
  }

  /// Tells a screen reader what a drop did. Best effort: the move itself
  /// already succeeded or reported its own failure.
  void _announce(String message) {
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        message,
        Directionality.of(context),
      ).catchError(
        (Object e, StackTrace s) => debugLog('plan builder: announce: $e\n$s'),
        test: (e) => e is Exception,
      ),
    );
  }

  PlanMeal _withPlace(PlanMeal m, MealType type, int order, String? block) =>
      PlanMeal(
        id: m.id,
        planDayId: m.planDayId,
        mealType: type,
        recipeId: m.recipeId,
        customName: m.customName,
        customIngredients: m.customIngredients,
        customSteps: m.customSteps,
        customImageUrl: m.customImageUrl,
        sortOrder: order,
        dayMealId: block,
      );

  /// Moves [block] to [index] in the day's order.
  Future<void> _moveBlock(PlanDay day, DayMeal block, int index) async {
    final l10n = AppLocalizations.of(context);
    final ids = [
      for (final b in _blocks(day))
        if (b.id != block.id) b.id,
    ];
    ids.insert(index.clamp(0, ids.length), block.id);
    if (ids.join() == _blocks(day).map((b) => b.id).join()) return;
    final label = dayMealLabels(_blocks(day), l10n)[block.id];
    commitHaptic();
    _announce('نُقل $label إلى الموضع ${index + 1}');
    try {
      await _notifier.reorderBlocks(day.id, ids);
    } on Exception catch (e, s) {
      debugLog('plan builder: reorder blocks failed: $e\n$s');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر حفظ الترتيب. ${describeError(e)}')),
        );
      }
    }
  }

  Future<void> _addSnack(PlanDay day, int index) async {
    if (_addingSnack) return;
    setState(() => _addingSnack = true);
    try {
      await runInk(
        context,
        () => _notifier.addSnack(day.id, index),
        success: 'أُضيف سناك.',
        failure: 'تعذّرت إضافة السناك.',
      );
    } finally {
      if (mounted) setState(() => _addingSnack = false);
    }
  }

  /// Runs one day copy at a time.
  Future<void> _copy(
    Future<void> Function() action, {
    required String success,
  }) async {
    if (_copying) return;
    setState(() => _copying = true);
    try {
      await runInk(context, action, success: success, failure: 'تعذّر النسخ.');
    } finally {
      if (mounted) setState(() => _copying = false);
    }
  }

  Future<void> _renameBlock(PlanDay day, DayMeal block, String label) async {
    final name = await showRenameSheet(context, current: block.title ?? label);
    if (name == null || !mounted) return;
    await runInk(
      context,
      () => _notifier.renameBlock(day.id, block.id, name),
      success: name.trim().isEmpty ? 'عاد الاسم إلى «سناك».' : 'سُمّي «$name».',
      failure: 'تعذّرت التسمية.',
    );
  }

  Future<void> _deleteBlock(PlanDay day, DayMeal block, String label) async {
    final l10n = AppLocalizations.of(context);
    final count =
        _blockMeals(day, block).length +
        day.foods
            .where((f) => _inBlock(day, f.dayMealId, f.mealType, block))
            .length;
    if (count > 0) {
      final ok = await confirmInk(
        context,
        title: 'حذف «$label»؟',
        body: 'يُحذف مع ${l10n.items(count)} فيه من هذا اليوم.',
        confirmLabel: 'حذف $label',
      );
      if (!ok || !mounted) return;
    }
    await runInk(
      context,
      () => _notifier.deleteBlock(day.id, block.id),
      success: 'حُذف $label.',
      failure: 'تعذّر الحذف.',
    );
  }

  /// The menu equivalent of dragging a block, plus rename and delete.
  void _blockMenu(PlanDay day, DayMeal block, String label) {
    final l10n = AppLocalizations.of(context);
    final blocks = _blocks(day);
    final index = blocks.indexWhere((b) => b.id == block.id);
    final names = dayMealLabels(blocks, l10n);
    launchInk(
      context,
      () => showInkSheet<void>(
        context,
        builder: (sheet) {
          void act(Future<void> Function() f) {
            Navigator.of(sheet).pop();
            launchInk(context, f);
          }

          return InkSheetScaffold(
            title: label,
            subtitle: 'اليوم ${day.dayNumber}',
            children: [
              InkGroup(
                children: [
                  if (index > 0)
                    InkRow(
                      leading: const InkIcon(InkIcons.chevronDown),
                      title: 'قبل ${names[blocks[index - 1].id]}',
                      onTap: () => act(() => _moveBlock(day, block, index - 1)),
                    ),
                  if (index < blocks.length - 1)
                    InkRow(
                      leading: const InkIcon(InkIcons.chevronDown),
                      title: 'بعد ${names[blocks[index + 1].id]}',
                      onTap: () => act(() => _moveBlock(day, block, index + 1)),
                    ),
                  if (block.isSnack)
                    InkRow(
                      leading: const InkIcon(InkIcons.edit),
                      title: 'تسمية السناك',
                      onTap: () => act(() => _renameBlock(day, block, label)),
                    ),
                  if (block.isSnack)
                    InkRow(
                      leading: InkIcon(
                        InkIcons.trash,
                        color: context.ink.dangerText,
                      ),
                      title: 'حذف $label',
                      titleStyle: context.type.bodyStrong.copyWith(
                        color: context.ink.dangerText,
                      ),
                      onTap: () => act(() => _deleteBlock(day, block, label)),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _applyOrder(PlanDetailState state, PlanDay day) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmInk(
      context,
      title: 'تطبيق ترتيب اليوم ${day.dayNumber} على كل الأيام؟',
      body:
          'تأخذ الأيام الأخرى ترتيب وجباته وأسماء سناكاته. لا يُحذف شيء: '
          'ما ينقص يوم يُضاف فارغًا، وما يزيد يبقى في آخره.',
      confirmLabel: 'تطبيق على ${l10n.days(state.days.length - 1)}',
    );
    if (!ok || !mounted) return;
    await runInk(
      context,
      () => _notifier.applyOrderToAllDays(day.id),
      success: 'طُبّق الترتيب على كل الأيام.',
      failure: 'تعذّر التطبيق.',
    );
  }

  Future<void> _deletePlan(PlanDetailState state) async {
    final confirmed = await confirmInk(
      context,
      title: 'حذف خطة ${state.plan.patientName}؟',
      body: 'تُحذف أيامها ووجباتها ومكملاتها معها. لا يمكن التراجع عن هذا.',
      confirmLabel: 'حذف الخطة',
    );
    if (!confirmed || !mounted) return;
    final ok = await runInk(
      context,
      () => ref.read(planWriterProvider).delete(state.plan.id),
      success: 'حُذفت خطة ${state.plan.patientName}.',
      failure: 'تعذّر الحذف.',
    );
    // Left (or already closed) during the request: a pop now would close
    // the page under the builder instead.
    if (!ok || !mounted) return;
    if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.of(context).pop();
  }

  void _more(PlanDetailState state) {
    final empty = state.days.every((d) => d.isEmpty);
    void act(BuildContext sheet, Future<void> Function() f) {
      Navigator.of(sheet).pop();
      launchInk(context, f);
    }

    launchInk(
      context,
      () => showInkSheet<void>(
        context,
        builder: (sheet) => InkSheetScaffold(
          title: state.plan.patientName,
          children: [
            InkGroup(
              children: [
                if (empty)
                  InkRow(
                    leading: const InkIcon(InkIcons.copy),
                    title: 'ابدأ من قالب',
                    subtitle: 'انسخ أيام خطة سابقة',
                    onTap: () => act(
                      sheet,
                      () => showTemplateSheet(context, target: state),
                    ),
                  ),
                InkRow(
                  leading: const InkIcon(InkIcons.file),
                  title: 'معاينة PDF ومشاركته',
                  onTap: () =>
                      act(sheet, () => openPdf(context, state.plan.id)),
                ),
                InkRow(
                  leading: InkIcon(
                    InkIcons.trash,
                    color: context.ink.dangerText,
                  ),
                  title: 'حذف الخطة',
                  titleStyle: context.type.bodyStrong.copyWith(
                    color: context.ink.dangerText,
                  ),
                  onTap: () => act(sheet, () => _deletePlan(state)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(planDetailProvider(widget.planId));
    return Scaffold(
      body: switch (detail) {
        AsyncValue(:final value?) => _loaded(context, value),
        AsyncError(:final error) => SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const InkTopBar(),
              InkWidth(
                child: InkErrorInline(
                  title: 'تعذّر فتح الخطة',
                  error: error,
                  onRetry: () =>
                      ref.invalidate(planDetailProvider(widget.planId)),
                ),
              ),
            ],
          ),
        ),
        _ => const _BuilderSkeleton(),
      },
    );
  }

  Widget _loaded(BuildContext context, PlanDetailState state) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final plan = state.plan;
    if (state.days.isEmpty) {
      return const SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkTopBar(),
            InkWidth(
              child: InkEmpty(
                line: 'لا أيام في هذه الخطة. تُنشأ الأيام مع الخطة.',
              ),
            ),
          ],
        ),
      );
    }
    final dayIndex = _day.clamp(0, state.days.length - 1);
    final day = state.days[dayIndex];
    final blocks = _blocks(day);
    final labels = dayMealLabels(blocks, l10n);
    final planEmpty = state.days.every((d) => d.isEmpty);
    final recipes = ref.watch(recipeListProvider);
    final names = {
      for (final r in recipes.valueOrNull ?? const <Recipe>[]) r.id: r,
    };
    final complete = state.days
        .where((d) => filledSlots(d) == MealType.planMealTypes.length)
        .length;
    final facts = [
      l10n.days(plan.durationDays),
      'مكتمل $complete من ${state.days.length}',
      if (plan.fastingHours != null) 'صيام ${plan.fastingHours} ساعة',
      if (plan.createdAt != null) 'أُنشئت ${l10n.dayMonth(plan.createdAt!)}',
    ].join(' · ');
    final emptyDays = state.days.where((d) => d.isEmpty).toList();
    // Taps cannot await: every action below goes through launchInk, which
    // keeps the future and reports what it does not report itself.
    void go(Future<Object?> Function() action) => launchInk(context, action);

    return Stack(
      children: [
        CustomScrollView(
          slivers: [
            SliverSafeArea(
              bottom: false,
              sliver: SliverToBoxAdapter(
                child: InkTopBar(
                  actions: [
                    InkIconButton(
                      icon: InkIcons.more,
                      tooltip: 'خيارات الخطة',
                      filled: true,
                      onPressed: () => _more(state),
                    ),
                  ],
                ),
              ),
            ),
            SliverInkWidth(
              sliver: SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(
                    top: InkSpace.s2,
                    bottom: InkSpace.s5,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'خطة',
                        style: t.captionStrong.copyWith(color: c.inkMuted),
                      ),
                      Semantics(
                        header: true,
                        child: Text(plan.patientName, style: t.title),
                      ),
                      const SizedBox(height: InkSpace.s1),
                      Text(facts, style: t.caption.copyWith(color: c.inkMuted)),
                    ],
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: InkWidth(padded: false, child: _ExtrasStrip(state: state)),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _DayBarDelegate(
                days: state.days,
                selected: dayIndex,
                effective: _effective,
                onSelect: (i) => setState(() => _day = i),
                extent: _DayBarDelegate.extentFor(context),
                background: c.canvas,
              ),
            ),
            SliverInkWidth(
              sliver: SliverList.list(
                children: [
                  const SizedBox(height: InkSpace.s3),
                  _DayMessage(planId: plan.id, day: day),
                  if (!day.isEmpty && emptyDays.isNotEmpty)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: InkButton(
                        label:
                            'انسخ اليوم ${day.dayNumber} إلى الأيام الفارغة '
                            '(${emptyDays.length})',
                        icon: InkIcons.copy,
                        kind: InkButtonKind.ghost,
                        compact: true,
                        busy: _copying,
                        onPressed: () => go(
                          () => _copy(
                            () async {
                              for (final d in emptyDays) {
                                await copyDay(_notifier, from: day, to: d);
                              }
                            },
                            success:
                                'نُسخ اليوم ${day.dayNumber} '
                                'إلى الأيام الفارغة.',
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: InkSpace.s3),
                  if (planEmpty)
                    _StartOptions(
                      onTemplate: () =>
                          go(() => showTemplateSheet(context, target: state)),
                      onFirstMeal: () => go(
                        () => showMealSheet(
                          context,
                          planId: plan.id,
                          planDayId: day.id,
                          dayNumber: day.dayNumber,
                          slot: MealType.breakfast,
                        ),
                      ),
                    )
                  else if (day.isEmpty && dayIndex > 0)
                    _RepeatDay(
                      from: state.days[dayIndex - 1],
                      busy: _copying,
                      onCopy: () => go(
                        () => _copy(
                          () => copyDay(
                            _notifier,
                            from: state.days[dayIndex - 1],
                            to: day,
                          ),
                          success:
                              'نُسخت وجبات اليوم '
                              '${state.days[dayIndex - 1].dayNumber}.',
                        ),
                      ),
                    ),
                  if (day.blocks.isNotEmpty && state.days.length > 1)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: InkButton.ghost(
                        label: 'طبّق هذا الترتيب على كل الأيام',
                        icon: InkIcons.copy,
                        compact: true,
                        onPressed: () => go(() => _applyOrder(state, day)),
                      ),
                    ),
                  for (final (i, block) in blocks.indexed) ...[
                    if (day.blocks.isNotEmpty)
                      _InsertSnack(
                        key: ValueKey('insert-${day.id}-$i'),
                        onAdd: () => go(() => _addSnack(day, i)),
                        onDropBlock: (b) => go(
                          () => _moveBlock(
                            day,
                            b,
                            i > blocks.indexWhere((x) => x.id == b.id)
                                ? i - 1
                                : i,
                          ),
                        ),
                      ),
                    _SlotBlock(
                      key: ValueKey('${day.id}-${block.id}'),
                      slot: block.mealType,
                      block: day.blocks.isEmpty ? null : block,
                      label: labels[block.id],
                      last: i == blocks.length - 1,
                      meals: _blockMeals(day, block),
                      recipes: names,
                      recipesLoading: recipes.isLoading && !recipes.hasValue,
                      onAdd: () => go(
                        () => showMealSheet(
                          context,
                          planId: plan.id,
                          planDayId: day.id,
                          dayNumber: day.dayNumber,
                          slot: block.mealType,
                          dayMealId: _realId(block),
                          sortOrder: _blockMeals(day, block).length,
                        ),
                      ),
                      foods: _blockFoods(day, block),
                      onAddFood: () => go(
                        () => showFoodPicker(
                          context,
                          planId: plan.id,
                          planDayId: day.id,
                          slot: block.mealType,
                          dayMealId: _realId(block),
                          label: labels[block.id],
                          sortOrder: day.foods
                              .where(
                                (f) => _inBlock(
                                  day,
                                  f.dayMealId,
                                  f.mealType,
                                  block,
                                ),
                              )
                              .length,
                        ),
                      ),
                      onRemoveFood: (f) => go(() => _removeFood(f)),
                      onOpen: (m) => go(
                        () => showMealSheet(
                          context,
                          planId: plan.id,
                          planDayId: day.id,
                          dayNumber: day.dayNumber,
                          slot: m.mealType,
                          dayMealId: m.dayMealId,
                          existing: m,
                        ),
                      ),
                      onDrop: (m, beforeId) =>
                          go(() => _move(day, m, block, beforeId: beforeId)),
                      onMenu: (m) => _mealMenu(day, m, names),
                      onBlockMenu: day.blocks.isEmpty
                          ? null
                          : () => _blockMenu(day, block, labels[block.id]!),
                    ),
                  ],
                  if (day.blocks.isNotEmpty)
                    _InsertSnack(
                      key: ValueKey('insert-${day.id}-end'),
                      onAdd: () => go(() => _addSnack(day, blocks.length)),
                      onDropBlock: (b) =>
                          go(() => _moveBlock(day, b, blocks.length - 1)),
                    ),
                  // Room to scroll the last block clear of the pinned bar,
                  // which grows with the text size.
                  SizedBox(
                    height: 96 + MediaQuery.textScalerOf(context).scale(48),
                  ),
                ],
              ),
            ),
          ],
        ),
        PositionedDirectional(
          start: 0,
          end: 0,
          bottom: 0,
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: InkSpace.s3),
            child: InkWidth(
              child: _TotalsBar(
                day: day,
                meals: _effective(day),
                planEmpty: planEmpty,
                onPdf: () => go(() => openPdf(context, plan.id)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Removes a food from a meal; Undo puts the same snapshot back.
  Future<void> _removeFood(MealFoodItem f) async {
    // Taken now: Undo may be tapped after this screen is gone.
    final notifier = _notifier;
    await runInk(
      context,
      () => notifier.removeFood(f.planDayId, f.id),
      success: 'حُذف ${f.name}.',
      failure: 'تعذّر الحذف.',
      onUndo: () => notifier.addFood(f.copyWith(id: '')),
    );
  }

  /// The menu equivalent of every drag, plus edit and delete.
  void _mealMenu(PlanDay day, PlanMeal meal, Map<String, Recipe> recipes) {
    final l10n = AppLocalizations.of(context);
    final blocks = _blocks(day);
    final labels = dayMealLabels(blocks, l10n);
    final home = blocks.firstWhere(
      (b) => _inBlock(day, meal.dayMealId, meal.mealType, b),
      orElse: () => blocks.first,
    );
    final siblings = _blockMeals(day, home);
    final index = siblings.indexWhere((m) => m.id == meal.id);
    final name = mealName(meal, recipes);
    launchInk(
      context,
      () => showInkSheet<void>(
        context,
        builder: (sheet) {
          void act(Future<Object?> Function() f) {
            Navigator.of(sheet).pop();
            launchInk(context, f);
          }

          return InkSheetScaffold(
            title: name,
            subtitle: '${labels[home.id]} · اليوم ${day.dayNumber}',
            children: [
              Text('نقل إلى', style: context.type.captionStrong),
              const SizedBox(height: InkSpace.s2),
              Wrap(
                spacing: InkSpace.s2,
                runSpacing: InkSpace.s2,
                children: [
                  for (final b in blocks)
                    if (b.id != home.id)
                      InkButton.secondary(
                        label: labels[b.id]!,
                        compact: true,
                        onPressed: () => act(() => _move(day, meal, b)),
                      ),
                ],
              ),
              const SizedBox(height: InkSpace.s5),
              InkGroup(
                children: [
                  if (index > 0)
                    InkRow(
                      title:
                          'تقديمها قبل '
                          '${mealName(siblings[index - 1], recipes)}',
                      onTap: () => act(
                        () => _move(
                          day,
                          meal,
                          home,
                          beforeId: siblings[index - 1].id,
                        ),
                      ),
                    ),
                  if (index >= 0 && index < siblings.length - 1)
                    InkRow(
                      title:
                          'تأخيرها بعد '
                          '${mealName(siblings[index + 1], recipes)}',
                      onTap: () => act(
                        () => _move(
                          day,
                          meal,
                          home,
                          beforeId: index + 2 < siblings.length
                              ? siblings[index + 2].id
                              : null,
                        ),
                      ),
                    ),
                  InkRow(
                    leading: const InkIcon(InkIcons.edit),
                    title: 'تعديل الوجبة',
                    onTap: () => act(
                      () => showMealSheet(
                        context,
                        planId: widget.planId,
                        planDayId: day.id,
                        dayNumber: day.dayNumber,
                        slot: meal.mealType,
                        dayMealId: meal.dayMealId,
                        existing: meal,
                      ),
                    ),
                  ),
                  InkRow(
                    leading: InkIcon(
                      InkIcons.trash,
                      color: context.ink.dangerText,
                    ),
                    title: 'حذف الوجبة',
                    titleStyle: context.type.bodyStrong.copyWith(
                      color: context.ink.dangerText,
                    ),
                    onTap: () => act(() {
                      // Taken now: Undo may be tapped after this screen is
                      // gone, when its ref can no longer be read.
                      final notifier = _notifier;
                      return runInk(
                        context,
                        () => notifier.deleteMeal(day.id, meal.id),
                        success: 'حُذفت $name.',
                        failure: 'تعذّر الحذف.',
                        onUndo: () => notifier.saveMeal(
                          PlanMeal(
                            id: 'new-${meal.id}',
                            planDayId: meal.planDayId,
                            mealType: meal.mealType,
                            recipeId: meal.recipeId,
                            customName: meal.customName,
                            customIngredients: meal.customIngredients,
                            customSteps: meal.customSteps,
                            customImageUrl: meal.customImageUrl,
                            sortOrder: meal.sortOrder,
                            dayMealId: meal.dayMealId,
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A meal's display name: hand-written name, the recipe's, or a word on
/// why there is none.
String mealName(
  PlanMeal m,
  Map<String, Recipe> recipes, {
  bool loading = false,
}) {
  final custom = m.customName?.trim();
  if (custom != null && custom.isNotEmpty) return custom;
  if (m.recipeId == null) return 'وجبة';
  return recipes[m.recipeId]?.name ?? (loading ? '…' : 'وصفة حُذفت من البنك');
}

class _ExtrasStrip extends ConsumerWidget {
  const _ExtrasStrip({required this.state});

  final PlanDetailState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final plan = state.plan;
    // Loaded early, so the drinks sheet opens with its list ready.
    ref.watch(helperDrinkListProvider);
    final entries = <(InkIcons, String, String, Future<void> Function())>[
      (
        InkIcons.drink,
        'المشروبات',
        state.drinkIds.isEmpty ? 'لا شيء' : '${state.drinkIds.length} مختارة',
        () => showDrinksSheet(context, planId: plan.id),
      ),
      (
        InkIcons.pill,
        'المكملات',
        state.supplements.isEmpty ? 'لا شيء' : '${state.supplements.length}',
        () => showSupplementsSheet(context, planId: plan.id),
      ),
      (
        InkIcons.listChecks,
        'المسموح والممنوع',
        state.foodListIds.isEmpty
            ? 'لا شيء'
            : l10n.items(state.foodListIds.length),
        () => showFoodListsSheet(context, planId: plan.id),
      ),
      (
        InkIcons.quote,
        'رسالة الختام',
        plan.closingMessage == null ? 'الافتراضية' : 'مخصصة',
        () => showClosingSheet(context, plan: plan),
      ),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: InkSpace.gutter,
      ),
      child: Row(
        children: [
          for (final (icon, title, value, open) in entries) ...[
            InkTile.card(
              onTap: () => launchInk(context, open),
              padding: const EdgeInsetsDirectional.fromSTEB(
                InkSpace.s4,
                InkSpace.s3,
                InkSpace.s5,
                InkSpace.s3,
              ),
              semanticLabel: '$title: $value',
              child: ExcludeSemantics(
                child: Row(
                  children: [
                    InkIcon(icon, size: InkSpace.iconSmall),
                    const SizedBox(width: InkSpace.s3),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: context.type.captionStrong),
                        Text(
                          value,
                          style: context.type.caption.copyWith(
                            color: context.ink.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: InkSpace.s2),
          ],
        ],
      ),
    );
  }
}

/// The pinned day switcher: one pill per day, each with a five-segment
/// fill showing how many meal slots that day has covered.
class _DayBarDelegate extends SliverPersistentHeaderDelegate {
  _DayBarDelegate({
    required this.days,
    required this.selected,
    required this.effective,
    required this.onSelect,
    required this.extent,
    required this.background,
  });

  final List<PlanDay> days;
  final int selected;
  final List<PlanMeal> Function(PlanDay) effective;
  final ValueChanged<int> onSelect;
  final double extent;
  final Color background;

  static double extentFor(BuildContext context) {
    final s = MediaQuery.textScalerOf(context);
    return s.scale(13) * 1.5 + 4 + 5 + 22 + InkSpace.s3 * 2;
  }

  @override
  double get minExtent => extent;
  @override
  double get maxExtent => extent;

  @override
  bool shouldRebuild(_DayBarDelegate old) =>
      old.days != days ||
      old.selected != selected ||
      old.extent != extent ||
      old.background != background;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    return ColoredBox(
      color: background,
      child: InkWidth(
        padded: false,
        child: _DayChips(days: days, selected: selected, onSelect: onSelect),
      ),
    );
  }
}

class _DayChips extends StatefulWidget {
  const _DayChips({
    required this.days,
    required this.selected,
    required this.onSelect,
  });

  final List<PlanDay> days;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  State<_DayChips> createState() => _DayChipsState();
}

class _DayChipsState extends State<_DayChips> {
  final _keys = <int, GlobalKey>{};

  @override
  void didUpdateWidget(_DayChips old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _keys[widget.selected]?.currentContext;
        if (ctx != null && mounted) {
          Scrollable.ensureVisible(
            ctx,
            alignment: 0.5,
            duration: context.motionFor(context.motion.change),
            curve: context.motion.easeOut,
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: InkSpace.gutter,
        vertical: InkSpace.s3,
      ),
      itemCount: widget.days.length,
      separatorBuilder: (_, _) => const SizedBox(width: InkSpace.s2),
      itemBuilder: (context, i) {
        final day = widget.days[i];
        final filled = filledSlots(day);
        final on = i == widget.selected;
        final total = MealType.planMealTypes.length;
        return Semantics(
          key: _keys.putIfAbsent(i, GlobalKey.new),
          button: true,
          selected: on,
          label: 'اليوم ${day.dayNumber}، $filled من $total فترات',
          excludeSemantics: true,
          child: Material(
            color: on ? c.selected : c.surface,
            shape: StadiumBorder(
              side: BorderSide(color: on ? c.selected : c.hairline),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => widget.onSelect(i),
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: InkSpace.s4,
                  vertical: InkSpace.s2 + 2,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'يوم ${day.dayNumber}',
                      style: (on ? t.captionStrong : t.caption).copyWith(
                        color: on ? c.onSelected : c.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var s = 0; s < total; s++)
                          Container(
                            width: 7,
                            height: 5,
                            margin: const EdgeInsetsDirectional.only(end: 2),
                            decoration: BoxDecoration(
                              borderRadius: InkSpace.pillRadius,
                              color: s < filled
                                  ? (on ? c.onSelected : c.progress)
                                  : (on
                                        ? c.onSelected.withValues(alpha: 0.25)
                                        : c.hairline),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DayMessage extends StatelessWidget {
  const _DayMessage({required this.planId, required this.day});

  final String planId;
  final PlanDay day;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    final msg = day.motivationalText?.trim() ?? '';
    return Semantics(
      button: true,
      label: msg.isEmpty
          ? 'رسالة اليوم ${day.dayNumber}: لم تُختر. إضافة رسالة'
          : 'رسالة اليوم ${day.dayNumber}: $msg. تعديل',
      excludeSemantics: true,
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: InkSpace.cardRadius,
          side: BorderSide(color: c.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => launchInk(
            context,
            () => showDayMessageSheet(context, planId: planId, day: day),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: InkSpace.s4,
              vertical: InkSpace.s3,
            ),
            child: Row(
              children: [
                InkIcon(
                  msg.isEmpty ? InkIcons.plus : InkIcons.quote,
                  size: InkSpace.iconSmall,
                  color: msg.isEmpty ? c.ink : c.inkMuted,
                ),
                const SizedBox(width: InkSpace.s3),
                Expanded(
                  child: Text(
                    msg.isEmpty ? 'رسالة لليوم ${day.dayNumber}' : msg,
                    style: msg.isEmpty ? t.captionStrong : t.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (msg.isNotEmpty)
                  InkIcon(
                    InkIcons.edit,
                    size: InkSpace.iconSmall,
                    color: c.inkMuted,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// On a plan with no meals at all: the template comes first.
class _StartOptions extends StatelessWidget {
  const _StartOptions({required this.onTemplate, required this.onFirstMeal});

  final VoidCallback onTemplate;
  final VoidCallback onFirstMeal;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: InkSpace.s5),
      child: InkTile(
        tone: InkTileTone.brand,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'خطة فارغة',
              style: t.captionStrong.copyWith(color: c.onBrandMuted),
            ),
            const SizedBox(height: InkSpace.s1),
            Text(
              'ابدأ من قالب، وعدّل ما يلزم',
              style: t.section.copyWith(color: c.onBrand),
            ),
            const SizedBox(height: InkSpace.s1),
            Text(
              'تُنسخ أيام خطة سابقة كما هي إلى هذه الخطة.',
              style: t.caption.copyWith(color: c.onBrandMuted),
            ),
            const SizedBox(height: InkSpace.s4),
            Wrap(
              spacing: InkSpace.s3,
              runSpacing: InkSpace.s2,
              children: [
                InkButton(
                  label: 'ابدأ من قالب',
                  icon: InkIcons.copy,
                  kind: InkButtonKind.accent,
                  onPressed: onTemplate,
                ),
                InkButton.secondary(
                  label: 'أو أضف أول وجبة',
                  icon: InkIcons.plus,
                  onPressed: onFirstMeal,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RepeatDay extends StatelessWidget {
  const _RepeatDay({
    required this.from,
    required this.onCopy,
    this.busy = false,
  });

  final PlanDay from;
  final VoidCallback onCopy;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    // Foods count too: copyDay copies a day's bank foods with its dishes.
    if (from.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: InkSpace.s4),
      child: InkButton.secondary(
        label: 'كرّر وجبات اليوم ${from.dayNumber}',
        icon: InkIcons.copy,
        expand: true,
        busy: busy,
        onPressed: onCopy,
      ),
    );
  }
}

/// One meal slot on the timeline: a node on the rail and a block holding
/// the slot's meals. The whole block accepts a dropped meal (it goes
/// last); each row accepts one too (it goes before that row).
class _SlotBlock extends StatefulWidget {
  const _SlotBlock({
    required this.slot,
    required this.last,
    required this.meals,
    required this.recipes,
    required this.recipesLoading,
    required this.onAdd,
    required this.onOpen,
    required this.onDrop,
    required this.onMenu,
    super.key,
    this.foods = const [],
    this.onAddFood,
    this.onRemoveFood,
    this.block,
    this.label,
    this.onBlockMenu,
  });

  /// The stored block (null before the day_meals migration: no drag, no
  /// menu).
  final DayMeal? block;
  final String? label;
  final VoidCallback? onBlockMenu;
  final List<MealFoodItem> foods;
  final VoidCallback? onAddFood;
  final ValueChanged<MealFoodItem>? onRemoveFood;
  final MealType slot;
  final bool last;
  final List<PlanMeal> meals;
  final Map<String, Recipe> recipes;
  final bool recipesLoading;
  final VoidCallback onAdd;
  final ValueChanged<PlanMeal> onOpen;
  final void Function(PlanMeal meal, String? beforeId) onDrop;
  final ValueChanged<PlanMeal> onMenu;

  @override
  State<_SlotBlock> createState() => _SlotBlockState();
}

class _SlotBlockState extends State<_SlotBlock> {
  static const _rail = 28.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final t = context.type;
    final filled = widget.meals.isNotEmpty || widget.foods.isNotEmpty;
    final name = widget.label ?? widget.slot.label(l10n);
    return DragTarget<PlanMeal>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (d) => widget.onDrop(d.data, null),
      builder: (context, candidates, _) {
        final hovering = candidates.isNotEmpty;
        return Stack(
          children: [
            // The rail: a hairline joining the slot nodes.
            if (!widget.last)
              PositionedDirectional(
                start: _rail / 2 - 1,
                top: 26,
                bottom: 0,
                child: Container(width: 2, color: c.hairline),
              ),
            PositionedDirectional(
              start: _rail / 2 - 7,
              top: 20,
              child: AnimatedContainer(
                duration: context.motionFor(context.motion.change),
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: filled ? c.ink : c.canvas,
                  border: Border.all(
                    color: filled ? c.ink : c.inkMuted,
                    width: 2,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: _rail + InkSpace.s2,
                bottom: InkSpace.s3,
              ),
              child: AnimatedContainer(
                duration: context.motionFor(context.motion.quick),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: InkSpace.cardRadius,
                  border: Border.all(
                    color: hovering ? c.progress : c.surface,
                    width: 2,
                  ),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          InkSpace.s4,
                          InkSpace.s2,
                          InkSpace.s3,
                          0,
                        ),
                        child: Row(
                          children: [
                            if (widget.block != null)
                              _BlockHandle(block: widget.block!, label: name),
                            Expanded(
                              child: Semantics(
                                header: true,
                                child: Text(name, style: t.section),
                              ),
                            ),
                            if (widget.onBlockMenu != null)
                              InkIconButton(
                                icon: InkIcons.more,
                                tooltip: 'خيارات $name',
                                onPressed: widget.onBlockMenu,
                              ),
                            if (widget.onAddFood != null) ...[
                              InkIconButton(
                                icon: InkIcons.apple,
                                tooltip: 'صنف من بنك الأطعمة إلى $name',
                                onPressed: widget.onAddFood,
                              ),
                              const SizedBox(width: InkSpace.s1),
                            ],
                            Semantics(
                              label: 'إضافة $name',
                              excludeSemantics: true,
                              child: Tooltip(
                                message: 'إضافة $name',
                                child: InkButton.secondary(
                                  label: 'إضافة',
                                  icon: InkIcons.plus,
                                  compact: true,
                                  onPressed: widget.onAdd,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!filled)
                        InkWell(
                          onTap: widget.onAdd,
                          borderRadius: InkSpace.cardRadius,
                          child: Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              InkSpace.s4,
                              0,
                              InkSpace.s4,
                              InkSpace.s4,
                            ),
                            child: Text(
                              hovering ? 'أفلت هنا' : 'لا وجبة بعد',
                              style: t.body.copyWith(color: c.inkMuted),
                            ),
                          ),
                        )
                      else
                        for (final m in widget.meals)
                          _MealRow(
                            key: ValueKey(m.id),
                            meal: m,
                            name: mealName(
                              m,
                              widget.recipes,
                              loading: widget.recipesLoading,
                            ),
                            recipe: widget.recipes[m.recipeId],
                            onOpen: () => widget.onOpen(m),
                            onMenu: () => widget.onMenu(m),
                            onDropBefore: (dragged) =>
                                widget.onDrop(dragged, m.id),
                          ),
                      for (final f in widget.foods)
                        FoodItemRow(
                          key: ValueKey('food-${f.id}'),
                          item: f,
                          onRemove: widget.onRemoveFood == null
                              ? null
                              : () => widget.onRemoveFood!(f),
                        ),
                      if (filled) const SizedBox(height: InkSpace.s2),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MealRow extends StatelessWidget {
  const _MealRow({
    required this.meal,
    required this.name,
    required this.recipe,
    required this.onOpen,
    required this.onMenu,
    required this.onDropBefore,
    super.key,
  });

  final PlanMeal meal;
  final String name;
  final Recipe? recipe;
  final VoidCallback onOpen;
  final VoidCallback onMenu;
  final ValueChanged<PlanMeal> onDropBefore;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final ingredients =
        meal.customIngredients ?? recipe?.ingredients ?? const [];
    final adjusted = meal.recipeId != null && meal.customIngredients != null;
    final detail = [
      if (adjusted) 'كميات معدّلة',
      if (meal.recipeId == null) 'يدوي',
      if (ingredients.isNotEmpty) ingredientSummary(ingredients),
    ].join(' · ');

    Widget row({bool ghost = false}) => Opacity(
      opacity: ghost ? 0.35 : 1,
      child: InkWell(
        onTap: onOpen,
        borderRadius: InkSpace.innerRadius,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(vertical: InkSpace.s2),
          child: Row(
            children: [
              // Grab here to drag straight away; long-press anywhere else.
              Draggable<PlanMeal>(
                data: meal,
                affinity: Axis.vertical,
                feedback: _DragFeedback(name: name),
                childWhenDragging: SizedBox.square(
                  dimension: InkSpace.hit,
                  child: Center(
                    child: InkIcon(InkIcons.grip, color: c.hairline),
                  ),
                ),
                child: Tooltip(
                  message: 'اسحب لنقل $name',
                  child: SizedBox.square(
                    dimension: InkSpace.hit,
                    child: Center(
                      child: InkIcon(InkIcons.grip, color: c.inkMuted),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: t.bodyStrong),
                    if (detail.isNotEmpty)
                      Text(
                        detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.caption.copyWith(color: c.inkMuted),
                      ),
                  ],
                ),
              ),
              InkIconButton(
                icon: InkIcons.more,
                tooltip: 'خيارات $name',
                onPressed: onMenu,
              ),
            ],
          ),
        ),
      ),
    );

    return DragTarget<PlanMeal>(
      onWillAcceptWithDetails: (d) => d.data.id != meal.id,
      onAcceptWithDetails: (d) => onDropBefore(d.data),
      builder: (context, candidates, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Insertion line where the dragged meal will land.
          AnimatedContainer(
            duration: context.motionFor(context.motion.quick),
            height: candidates.isEmpty ? 0 : 3,
            margin: const EdgeInsetsDirectional.symmetric(
              horizontal: InkSpace.s4,
            ),
            decoration: BoxDecoration(
              color: c.progress,
              borderRadius: InkSpace.pillRadius,
            ),
          ),
          Semantics(
            label: '$name. $detail',
            hint: 'اضغط للتعديل',
            customSemanticsActions: {
              const CustomSemanticsAction(label: 'نقل أو حذف'): onMenu,
            },
            child: LongPressDraggable<PlanMeal>(
              data: meal,
              feedback: _DragFeedback(name: name),
              childWhenDragging: row(ghost: true),
              child: row(),
            ),
          ),
        ],
      ),
    );
  }
}

/// The lifted meal under the finger: the one floating element on this
/// screen, so it gets the soft shadow.
class _DragFeedback extends StatelessWidget {
  const _DragFeedback({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final width = (MediaQuery.sizeOf(context).width - InkSpace.gutter * 2 - 36)
        .clamp(200.0, InkSpace.maxContent - 80);
    return Directionality(
      textDirection: Directionality.of(context),
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: width,
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: InkSpace.s4,
            vertical: InkSpace.s4,
          ),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: InkSpace.cardRadius,
            border: Border.all(color: c.progress, width: 2),
            boxShadow: context.space.floatingShadow,
          ),
          child: Row(
            children: [
              InkIcon(InkIcons.grip, color: c.inkMuted),
              const SizedBox(width: InkSpace.s3),
              Expanded(child: Text(name, style: context.type.bodyStrong)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The pinned frosted bar: the open day's five slots filling live and the
/// PDF action. One line of text, so it stays short at large text sizes.
class _TotalsBar extends StatelessWidget {
  const _TotalsBar({
    required this.day,
    required this.meals,
    required this.planEmpty,
    required this.onPdf,
  });

  final PlanDay day;
  final List<PlanMeal> meals;
  final bool planEmpty;
  final VoidCallback onPdf;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final t = context.type;
    const slots = MealType.planMealTypes;
    // A slot holding only bank foods is filled too, as on the day chips.
    bool isFilled(MealType s) =>
        meals.any((m) => m.mealType == s) ||
        day.foods.any((f) => f.mealType == s);
    final filled = slots.where(isFilled).length;
    return FrostedBar(
      radius: InkSpace.tileRadius,
      padding: const EdgeInsetsDirectional.fromSTEB(
        InkSpace.s5,
        InkSpace.s3,
        InkSpace.s3,
        InkSpace.s3,
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              container: true,
              label:
                  'اليوم ${day.dayNumber}: $filled من ${slots.length} فترات، '
                  '${l10n.meals(meals.length)}',
              child: ExcludeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        // "3/5" reads left to right whatever the page does.
                        Row(
                          textDirection: TextDirection.ltr,
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            CountUp(
                              value: filled.toDouble(),
                              style: t.number.copyWith(color: c.accent),
                            ),
                            Text(
                              '/${slots.length}',
                              textDirection: TextDirection.ltr,
                              style: t.numberSmall.copyWith(
                                color: c.onInverseMuted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: InkSpace.s2),
                        Flexible(
                          child: Text(
                            'يوم ${day.dayNumber}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.captionStrong.copyWith(color: c.onInverse),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: InkSpace.s2),
                    Row(
                      children: [
                        for (final s in slots)
                          Expanded(
                            child: AnimatedContainer(
                              duration: context.motionFor(
                                context.motion.change,
                              ),
                              curve: context.motion.easeOut,
                              height: 6,
                              margin: const EdgeInsetsDirectional.only(end: 3),
                              decoration: BoxDecoration(
                                borderRadius: InkSpace.pillRadius,
                                color: isFilled(s)
                                    ? c.accent
                                    : c.onInverseMuted.withValues(alpha: 0.25),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: InkSpace.s3),
          // On an empty plan the export is still there, but quiet.
          InkButton(
            label: 'PDF',
            icon: InkIcons.file,
            kind: planEmpty ? InkButtonKind.secondary : InkButtonKind.accent,
            onPressed: onPdf,
          ),
        ],
      ),
    );
  }
}

class _BuilderSkeleton extends StatelessWidget {
  const _BuilderSkeleton();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: DelayedReveal(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const InkTopBar(),
            InkWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: InkSpace.s2),
                  const Skeleton(width: 80, height: 12),
                  const SizedBox(height: InkSpace.s2),
                  const Skeleton(width: 200, height: 30),
                  const SizedBox(height: InkSpace.s6),
                  Row(
                    children: [
                      for (var i = 0; i < 3; i++) ...[
                        const Expanded(
                          child: Skeleton(
                            height: 56,
                            radius: InkSpace.cardRadius,
                          ),
                        ),
                        const SizedBox(width: InkSpace.s2),
                      ],
                    ],
                  ),
                  const SizedBox(height: InkSpace.s5),
                  const Skeleton(height: 44, radius: InkSpace.pillRadius),
                  const SizedBox(height: InkSpace.s5),
                  for (var i = 0; i < 3; i++) ...[
                    const Padding(
                      padding: EdgeInsetsDirectional.only(start: 36),
                      child: Skeleton(height: 96, radius: InkSpace.cardRadius),
                    ),
                    const SizedBox(height: InkSpace.s3),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A food from a bank inside a meal: its snapshot name, portions and
/// calories, and remove (with Undo).
class FoodItemRow extends StatelessWidget {
  const FoodItemRow({required this.item, super.key, this.onRemove});

  final MealFoodItem item;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    final portions = Format.num(item.portions);
    final measure = (item.householdMeasure ?? '').isEmpty
        ? '$portions حصة'
        : '$portions × ${item.householdMeasure}';
    return InkRow(
      padding: const EdgeInsetsDirectional.fromSTEB(
        InkSpace.s4,
        InkSpace.s1,
        InkSpace.s1,
        InkSpace.s1,
      ),
      leading: InkIcon(
        InkIcons.apple,
        size: InkSpace.iconSmall,
        color: c.inkMuted,
      ),
      title: item.name,
      titleStyle: t.body,
      subtitle: [
        measure,
        if (item.kcal != null) '${item.kcal!.round()} سعرة',
      ].join(' · '),
      trailing: onRemove == null
          ? null
          : InkIconButton(
              icon: InkIcons.close,
              tooltip: 'إزالة ${item.name}',
              onPressed: onRemove,
            ),
    );
  }
}

/// The grip on a block's header: long-press and drag the block to another
/// place in the day (or use its menu).
class _BlockHandle extends StatelessWidget {
  const _BlockHandle({required this.block, required this.label});

  final DayMeal block;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final handle = Padding(
      padding: const EdgeInsetsDirectional.only(end: InkSpace.s2),
      child: InkIcon(InkIcons.grip, color: c.inkMuted),
    );
    return Semantics(
      label: 'اسحب لنقل $label',
      child: LongPressDraggable<DayMeal>(
        data: block,
        feedback: Material(
          color: c.surface,
          shape: const RoundedRectangleBorder(
            borderRadius: InkSpace.cardRadius,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: InkSpace.s4,
              vertical: InkSpace.s3,
            ),
            child: Text(label, style: context.type.section),
          ),
        ),
        child: handle,
      ),
    );
  }
}

/// Between two blocks: "add a snack here", and where a dragged block
/// lands.
class _InsertSnack extends StatelessWidget {
  const _InsertSnack({
    required this.onAdd,
    required this.onDropBlock,
    super.key,
  });

  final VoidCallback onAdd;
  final ValueChanged<DayMeal> onDropBlock;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    return DragTarget<DayMeal>(
      onAcceptWithDetails: (d) => onDropBlock(d.data),
      builder: (context, candidates, _) {
        final hovering = candidates.isNotEmpty;
        return AnimatedContainer(
          duration: context.motionFor(context.motion.quick),
          margin: const EdgeInsetsDirectional.only(start: 28 + InkSpace.s2),
          decoration: BoxDecoration(
            color: hovering ? c.selected : null,
            borderRadius: InkSpace.innerRadius,
          ),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: hovering
                ? Padding(
                    padding: const EdgeInsetsDirectional.all(InkSpace.s3),
                    child: Text(
                      'أفلت هنا',
                      style: context.type.captionStrong.copyWith(
                        color: c.onSelected,
                      ),
                    ),
                  )
                : InkButton.ghost(
                    label: 'سناك هنا',
                    icon: InkIcons.plus,
                    compact: true,
                    onPressed: onAdd,
                  ),
          ),
        );
      },
    );
  }
}

/// Names a snack ("سناك الصباح"). Empty puts back the plain name.
Future<String?> showRenameSheet(
  BuildContext context, {
  required String current,
}) => showInkSheet<String>(
  context,
  builder: (_) => _RenameSheet(current: current),
);

class _RenameSheet extends StatefulWidget {
  const _RenameSheet({required this.current});
  final String current;
  @override
  State<_RenameSheet> createState() => _RenameSheetState();
}

class _RenameSheetState extends State<_RenameSheet> {
  late final _name = TextEditingController(text: widget.current);
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    if (_form.currentState?.validate() ?? false) {
      Navigator.of(context).pop(_name.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return InkSheetScaffold(
      title: 'تسمية السناك',
      subtitle: 'يظهر الاسم في الخطة وملف PDF. اتركه فارغًا ليعود «سناك».',
      primary: InkButton(label: 'حفظ', expand: true, onPressed: _save),
      children: [
        Form(
          key: _form,
          child: InkField(
            label: 'الاسم',
            controller: _name,
            autofocus: true,
            hint: 'مثال: سناك الصباح',
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            validator: (v) => v.trim().length > 60 ? l10n.fieldTooLong : null,
          ),
        ),
      ],
    );
  }
}
