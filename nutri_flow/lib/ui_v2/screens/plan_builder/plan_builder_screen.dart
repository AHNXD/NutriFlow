import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/meal_food_item.dart';
import '../../../models/meal_type.dart';
import '../../../models/plan_day.dart';
import '../../../models/plan_meal.dart';
import '../../../models/recipe.dart';
import '../../../providers/drink_supplement_providers.dart';
import '../../../providers/plan_providers.dart';
import '../../../providers/recipe_providers.dart';
import '../../components/buttons.dart';
import '../../components/figures.dart';
import '../../components/haptics.dart';
import '../../components/ink_icon.dart';
import '../../components/list_editors.dart';
import '../../components/page.dart';
import '../../components/sheets.dart';
import '../../components/states.dart';
import '../../components/surfaces.dart';
import '../../data/derived.dart';
import '../../icons/ink_icons.dart';
import '../../routes.dart';
import '../../theme/ink_tokens.dart';
import '../../util/format.dart';
import 'food_picker_sheet.dart';
import 'meal_sheet.dart';
import 'plan_sheets.dart';

/// Pattern: Detail / Record, edited in place. One plan: its extras, a day
/// switcher, and the day as a vertical timeline of five meal blocks. Meals
/// drag to reorder within a block and to move between blocks; every drag
/// has a menu equivalent. The frosted bar pinned at the bottom fills as
/// the day fills.
class PlanBuilderScreen extends ConsumerStatefulWidget {
  const PlanBuilderScreen({super.key, required this.planId});

  final String planId;

  @override
  ConsumerState<PlanBuilderScreen> createState() => _PlanBuilderScreenState();
}

class _PlanBuilderScreenState extends ConsumerState<PlanBuilderScreen> {
  int _day = 0;

  /// Moves shown before the server confirms them, by meal id.
  final Map<String, PlanMeal> _pending = {};

  PlanDetailNotifier get _notifier =>
      ref.read(planDetailProvider(widget.planId).notifier);

  List<PlanMeal> _effective(PlanDay day) => [
    for (final m in day.meals) _pending[m.id] ?? m,
  ];

  List<PlanMeal> _slotMeals(PlanDay day, MealType slot) {
    final list = [
      for (final m in _effective(day))
        if (m.mealType == slot) m,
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

  /// Puts [meal] into [slot], before [beforeId] (or last), renumbers that
  /// slot, shows the result at once and saves the meals that changed.
  Future<void> _move(
    PlanDay day,
    PlanMeal meal,
    MealType slot, {
    String? beforeId,
  }) async {
    final target = [
      for (final m in _slotMeals(day, slot))
        if (m.id != meal.id) m,
    ];
    var at = beforeId == null
        ? target.length
        : target.indexWhere((m) => m.id == beforeId);
    if (at < 0) at = target.length;
    target.insert(at, meal);
    final changed = <PlanMeal>[
      for (var i = 0; i < target.length; i++)
        if (target[i].sortOrder != i || target[i].mealType != slot)
          _withPlace(target[i], slot, i),
    ];
    if (changed.isEmpty) return;
    setState(() {
      for (final m in changed) {
        _pending[m.id] = m;
      }
    });
    commitHaptic();
    SemanticsService.sendAnnouncement(
      View.of(context),
      'نُقلت إلى ${slot.labelAr}',
      Directionality.of(context),
    );
    try {
      for (final m in changed) {
        await _notifier.saveMeal(m);
      }
    } catch (e) {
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

  PlanMeal _withPlace(PlanMeal m, MealType type, int order) => PlanMeal(
    id: m.id,
    planDayId: m.planDayId,
    mealType: type,
    recipeId: m.recipeId,
    customName: m.customName,
    customIngredients: m.customIngredients,
    customSteps: m.customSteps,
    customImageUrl: m.customImageUrl,
    sortOrder: order,
  );

  Future<void> _deletePlan(PlanDetailState state) async {
    final confirmed = await confirmInk(
      context,
      title: 'حذف خطة ${state.plan.patientName}؟',
      body: 'تُحذف أيامها ووجباتها ومكملاتها معها. لا يمكن التراجع عن هذا.',
      confirmLabel: 'حذف الخطة',
    );
    if (!confirmed || !mounted) return;
    final nav = Navigator.of(context);
    final ok = await runInk(
      context,
      () => ref.read(planListProvider.notifier).delete(state.plan.id),
      success: 'حُذفت خطة ${state.plan.patientName}.',
      failure: 'تعذّر الحذف.',
    );
    if (ok) nav.pop();
  }

  void _more(PlanDetailState state) {
    final empty = state.days.every((d) => d.isEmpty);
    showInkSheet<void>(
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
                  onTap: () {
                    Navigator.of(sheet).pop();
                    showTemplateSheet(context, target: state);
                  },
                ),
              InkRow(
                leading: const InkIcon(InkIcons.file),
                title: 'معاينة PDF ومشاركته',
                onTap: () {
                  Navigator.of(sheet).pop();
                  openPdf(context, state.plan.id);
                },
              ),
              InkRow(
                leading: InkIcon(InkIcons.trash, color: context.ink.dangerText),
                title: 'حذف الخطة',
                titleStyle: context.type.bodyStrong.copyWith(
                  color: context.ink.dangerText,
                ),
                onTap: () {
                  Navigator.of(sheet).pop();
                  _deletePlan(state);
                },
              ),
            ],
          ),
        ],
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
    final t = context.type;
    final c = context.ink;
    final plan = state.plan;
    if (state.days.isEmpty) {
      return SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const InkTopBar(),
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
    final planEmpty = state.days.every((d) => d.isEmpty);
    final recipes = ref.watch(recipeListProvider);
    final names = {
      for (final r in recipes.valueOrNull ?? const <Recipe>[]) r.id: r,
    };
    final complete = state.days
        .where((d) => filledSlots(d) == MealType.planMealTypes.length)
        .length;
    final facts = [
      Fmt.days(plan.durationDays),
      'مكتمل $complete من ${state.days.length}',
      if (plan.fastingHours != null) 'صيام ${plan.fastingHours} ساعة',
      if (plan.createdAt != null) 'أُنشئت ${Fmt.dayMonth(plan.createdAt!)}',
    ].join(' · ');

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
                  if (day.meals.isNotEmpty &&
                      state.days.any((d) => d.isEmpty))
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: InkButton.ghost(
                        label:
                            'انسخ اليوم ${day.dayNumber} إلى الأيام الفارغة (${state.days.where((d) => d.isEmpty).length})',
                        icon: InkIcons.copy,
                        compact: true,
                        onPressed: () => runInk(
                          context,
                          () async {
                            for (final d in state.days.where(
                              (d) => d.isEmpty,
                            )) {
                              await copyDay(_notifier, from: day, to: d);
                            }
                          },
                          success:
                              'نُسخ اليوم ${day.dayNumber} إلى الأيام الفارغة.',
                          failure: 'تعذّر النسخ.',
                        ),
                      ),
                    ),
                  const SizedBox(height: InkSpace.s3),
                  if (planEmpty)
                    _StartOptions(
                      onTemplate: () =>
                          showTemplateSheet(context, target: state),
                      onFirstMeal: () => showMealSheet(
                        context,
                        planId: plan.id,
                        planDayId: day.id,
                        dayNumber: day.dayNumber,
                        slot: MealType.breakfast,
                      ),
                    )
                  else if (day.isEmpty && dayIndex > 0)
                    _RepeatDay(
                      from: state.days[dayIndex - 1],
                      onCopy: () => runInk(
                        context,
                        () => copyDay(
                          _notifier,
                          from: state.days[dayIndex - 1],
                          to: day,
                        ),
                        success: 'نُسخت وجبات اليوم $dayIndex.',
                        failure: 'تعذّر النسخ.',
                      ),
                    ),
                  for (final (i, slot) in MealType.planMealTypes.indexed)
                    _SlotBlock(
                      key: ValueKey('${day.id}-${slot.value}'),
                      slot: slot,
                      last: i == MealType.planMealTypes.length - 1,
                      meals: _slotMeals(day, slot),
                      recipes: names,
                      recipesLoading: recipes.isLoading && !recipes.hasValue,
                      onAdd: () => showMealSheet(
                        context,
                        planId: plan.id,
                        planDayId: day.id,
                        dayNumber: day.dayNumber,
                        slot: slot,
                        sortOrder: _slotMeals(day, slot).length,
                      ),
                      foods: [
                        for (final f in day.foods)
                          if (f.mealType == slot) f,
                      ],
                      onAddFood: () => showFoodPicker(
                        context,
                        planId: plan.id,
                        planDayId: day.id,
                        slot: slot,
                        sortOrder: day.foods
                            .where((f) => f.mealType == slot)
                            .length,
                      ),
                      onRemoveFood: (f) => _removeFood(f),
                      onOpen: (m) => showMealSheet(
                        context,
                        planId: plan.id,
                        planDayId: day.id,
                        dayNumber: day.dayNumber,
                        slot: m.mealType,
                        existing: m,
                      ),
                      onDrop: (m, beforeId) =>
                          _move(day, m, slot, beforeId: beforeId),
                      onMenu: (m) => _mealMenu(day, m, names),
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
                onPdf: () => openPdf(context, plan.id),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Removes a food from a meal; Undo puts the same snapshot back.
  Future<void> _removeFood(MealFoodItem f) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _notifier.removeFood(f.planDayId, f.id);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('حُذف ${f.name}.'),
            action: SnackBarAction(
              label: 'تراجع',
              onPressed: () => _notifier.addFood(f.copyWith(id: '')),
            ),
          ),
        );
    } catch (e) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('تعذّر الحذف. ${describeError(e)}')),
        );
    }
  }

  /// The menu equivalent of every drag, plus edit and delete.
  void _mealMenu(PlanDay day, PlanMeal meal, Map<String, Recipe> recipes) {
    final siblings = _slotMeals(day, meal.mealType);
    final index = siblings.indexWhere((m) => m.id == meal.id);
    final name = mealName(meal, recipes, false);
    showInkSheet<void>(
      context,
      builder: (sheet) {
        void act(VoidCallback f) {
          Navigator.of(sheet).pop();
          f();
        }

        return InkSheetScaffold(
          title: name,
          subtitle: '${meal.mealType.labelAr} · اليوم ${day.dayNumber}',
          children: [
            Text('نقل إلى', style: context.type.captionStrong),
            const SizedBox(height: InkSpace.s2),
            Wrap(
              spacing: InkSpace.s2,
              runSpacing: InkSpace.s2,
              children: [
                for (final slot in MealType.planMealTypes)
                  if (slot != meal.mealType)
                    InkButton.secondary(
                      label: slot.labelAr,
                      compact: true,
                      onPressed: () => act(() => _move(day, meal, slot)),
                    ),
              ],
            ),
            const SizedBox(height: InkSpace.s5),
            InkGroup(
              children: [
                if (index > 0)
                  InkRow(
                    title:
                        'تقديمها قبل ${mealName(siblings[index - 1], recipes, false)}',
                    onTap: () => act(
                      () => _move(
                        day,
                        meal,
                        meal.mealType,
                        beforeId: siblings[index - 1].id,
                      ),
                    ),
                  ),
                if (index >= 0 && index < siblings.length - 1)
                  InkRow(
                    title:
                        'تأخيرها بعد ${mealName(siblings[index + 1], recipes, false)}',
                    onTap: () => act(
                      () => _move(
                        day,
                        meal,
                        meal.mealType,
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
                  onTap: () => act(
                    () => runInk(
                      context,
                      () => _notifier.deleteMeal(day.id, meal.id),
                      success: 'حُذفت $name.',
                      failure: 'تعذّر الحذف.',
                      onUndo: () => _notifier.saveMeal(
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
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// A meal's display name: hand-written name, the recipe's, or a word on
/// why there is none.
String mealName(PlanMeal m, Map<String, Recipe> recipes, bool loading) {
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
    final plan = state.plan;
    // Loaded early, so the drinks sheet opens with its list ready.
    ref.watch(helperDrinkListProvider);
    final entries = <(InkIcons, String, String, VoidCallback)>[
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
            : Fmt.items(state.foodListIds.length),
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
          for (final (icon, title, value, onTap) in entries) ...[
            InkTile.card(
              onTap: onTap,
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
          onTap: () => showDayMessageSheet(context, planId: planId, day: day),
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
  const _RepeatDay({required this.from, required this.onCopy});

  final PlanDay from;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    if (from.meals.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: InkSpace.s4),
      child: InkButton.secondary(
        label: 'كرّر وجبات اليوم ${from.dayNumber}',
        icon: InkIcons.copy,
        expand: true,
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
    super.key,
    required this.slot,
    required this.last,
    required this.meals,
    required this.recipes,
    required this.recipesLoading,
    required this.onAdd,
    required this.onOpen,
    required this.onDrop,
    required this.onMenu,
    this.foods = const [],
    this.onAddFood,
    this.onRemoveFood,
  });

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
    final c = context.ink;
    final t = context.type;
    final filled = widget.meals.isNotEmpty || widget.foods.isNotEmpty;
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
                            Expanded(
                              child: Semantics(
                                header: true,
                                child: Text(
                                  widget.slot.labelAr,
                                  style: t.section,
                                ),
                              ),
                            ),
                            if (widget.onAddFood != null) ...[
                              InkIconButton(
                                icon: InkIcons.apple,
                                tooltip:
                                    'صنف من بنك الأطعمة إلى ${widget.slot.labelAr}',
                                onPressed: widget.onAddFood!,
                              ),
                              const SizedBox(width: InkSpace.s1),
                            ],
                            Semantics(
                              label: 'إضافة ${widget.slot.labelAr}',
                              excludeSemantics: true,
                              child: Tooltip(
                                message: 'إضافة ${widget.slot.labelAr}',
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
                              widget.recipesLoading,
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
    super.key,
    required this.meal,
    required this.name,
    required this.recipe,
    required this.onOpen,
    required this.onMenu,
    required this.onDropBefore,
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
            crossAxisAlignment: CrossAxisAlignment.center,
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
    final c = context.ink;
    final t = context.type;
    final slots = MealType.planMealTypes;
    final filled = slots.where((s) => meals.any((m) => m.mealType == s)).length;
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
                  '${Fmt.meals(meals.length)}',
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
                                color: meals.any((m) => m.mealType == s)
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
  const FoodItemRow({super.key, required this.item, this.onRemove});

  final MealFoodItem item;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final t = context.type;
    final c = context.ink;
    final portions = Fmt.num(item.portions);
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
      leading: InkIcon(InkIcons.apple, size: InkSpace.iconSmall, color: c.inkMuted),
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
              onPressed: onRemove!,
            ),
    );
  }
}
