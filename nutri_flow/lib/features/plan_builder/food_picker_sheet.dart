import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/core/text/fold.dart';
import 'package:nutri_flow/data/providers/exchange_food_providers.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/data/repositories/exchange_food_repository.dart';
import 'package:nutri_flow/features/plan_builder/launch_ink.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/food/food_sheets.dart';
import 'package:nutri_flow/widgets/food/food_tab.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

const _place = 'picker';

/// Adds a food from either bank to one meal of a day, without leaving the
/// builder: the same Public / My bank tabs, search and "Save to my bank"
/// as the food bank; then how many portions.
Future<void> showFoodPicker(
  BuildContext context, {
  required String planId,
  required String planDayId,
  required MealType slot,
  required int sortOrder,
  String? dayMealId,
  String? label,
}) => showInkSheet<void>(
  context,
  fullHeight: true,
  builder: (_) => _FoodPicker(
    planId: planId,
    planDayId: planDayId,
    slot: slot,
    sortOrder: sortOrder,
    dayMealId: dayMealId,
    label: label ?? slot.labelAr,
  ),
);

class _FoodPicker extends ConsumerStatefulWidget {
  const _FoodPicker({
    required this.planId,
    required this.planDayId,
    required this.slot,
    required this.sortOrder,
    required this.label,
    this.dayMealId,
  });

  final String? dayMealId;
  final String label;
  final String planId;
  final String planDayId;
  final MealType slot;
  final int sortOrder;

  @override
  ConsumerState<_FoodPicker> createState() => _FoodPickerState();
}

class _FoodPickerState extends ConsumerState<_FoodPicker> {
  final _search = TextEditingController();
  Timer? _debounce;
  FoodTab _tab = FoodTab.mine;
  ExchangeFood? _chosen;
  double _portions = 1;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _search.text = ref.read(foodQueryProvider(_place)).text;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String text) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const InkMotion().change, () {
      final q = ref.read(foodQueryProvider(_place));
      ref.read(foodQueryProvider(_place).notifier).state = FoodQuery(
        text: text.trim(),
        by: q.by,
      );
    });
  }

  /// The next page of public foods. Never throws: a failure is said.
  Future<void> _loadMore() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await ref.read(publicFoodsProvider(_place).notifier).loadMore();
    } on Exception catch (e, s) {
      debugLog('food picker: load more failed: $e\n$s');
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('تعذّر تحميل المزيد. ${describeError(e)}')),
        );
    }
  }

  void _onLoadMore() => unawaited(_loadMore());

  Future<void> _add() async {
    final food = _chosen;
    if (food == null || _busy) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    final ok = await runInk(
      context,
      () => ref
          .read(planDetailProvider(widget.planId).notifier)
          .addFood(
            MealFoodItem.fromFood(
              food,
              planDayId: widget.planDayId,
              mealType: widget.slot,
              portions: _portions,
              sortOrder: widget.sortOrder,
              dayMealId: widget.dayMealId,
            ),
          ),
      success: 'أُضيف ${food.name} إلى ${widget.label}.',
      failure: 'تعذّرت الإضافة.',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final chosen = _chosen;
    if (chosen != null) return _portionsStep(context, chosen);
    final query = ref.watch(foodQueryProvider(_place));
    final publicFoods = _tab == FoodTab.public
        ? ref.watch(publicFoodsProvider(_place))
        : null;
    final async = switch (_tab) {
      FoodTab.mine => ref.watch(exchangeFoodListProvider),
      FoodTab.public => publicFoods!.whenData((p) => p.items),
    };
    final page = publicFoods?.valueOrNull;
    final all = async.valueOrNull ?? const <ExchangeFood>[];
    final shown = _tab == FoodTab.public
        ? all
        : [
            for (final f in all)
              if (Fold.matches(f.name, _search.text)) f,
          ];
    return InkSheetScaffold(
      title: 'صنف إلى ${widget.label}',
      children: [
        InkSegmented<FoodTab>(
          semanticLabel: 'أي الأطعمة',
          segments: const [(FoodTab.public, 'عام'), (FoodTab.mine, 'بنكي')],
          selected: _tab,
          onChanged: (t) => setState(() => _tab = t),
        ),
        const SizedBox(height: InkSpace.s3),
        InkSearchField(
          controller: _search,
          inSheet: true,
          hint: _tab == FoodTab.public && query.by == FoodSearchBy.owner
              ? 'ابحث باسم الأخصائي'
              : 'ابحث باسم الصنف',
          onChanged: _onSearch,
        ),
        if (_tab == FoodTab.public) ...[
          const SizedBox(height: InkSpace.s2),
          InkSegmented<FoodSearchBy>(
            semanticLabel: 'البحث في',
            segments: const [
              (FoodSearchBy.food, 'اسم الصنف'),
              (FoodSearchBy.owner, 'اسم الأخصائي'),
            ],
            selected: query.by,
            onChanged: (by) =>
                ref.read(foodQueryProvider(_place).notifier).state = FoodQuery(
                  text: query.text,
                  by: by,
                ),
          ),
        ],
        const SizedBox(height: InkSpace.s4),
        switch (async) {
          AsyncError(:final error) when !async.hasValue => InkErrorInline(
            title: 'تعذّر تحميل الأصناف',
            error: error,
            onRetry: () => _tab == FoodTab.public
                ? ref.invalidate(publicFoodsProvider(_place))
                : ref.invalidate(exchangeFoodListProvider),
          ),
          _ when !async.hasValue => const DelayedReveal(
            child: Skeleton(height: 220),
          ),
          _ when shown.isEmpty => InkEmpty(
            line: _search.text.trim().isNotEmpty
                ? 'لا نتائج لـ «${_search.text.trim()}».'
                : _tab == FoodTab.public
                ? 'لم يشارك أحد أصنافًا بعد.'
                : 'بنكك فارغ. ابحث في «عام» واحفظ ما تحتاج.',
          ),
          _ => InkGroup(
            children: [
              for (final f in shown)
                InkRow(
                  title: f.name,
                  subtitle: [
                    '${f.macros().kcal.round()} سعرة',
                    if ((f.householdMeasure ?? '').isNotEmpty)
                      f.householdMeasure!,
                    if (!f.isMine && f.ownerName != null) f.ownerName!,
                  ].join(' · '),
                  onTap: () => setState(() {
                    _chosen = f;
                    _portions = 1;
                  }),
                  trailing: _tab == FoodTab.public
                      ? SaveFoodButton(
                          saved: f.isSaved,
                          onSave: () => launchInk(
                            context,
                            () => saveFoodToMyBank(context, ref, _place, f),
                          ),
                        )
                      : null,
                ),
            ],
          ),
        },
        if (page != null && page.hasMore && async.hasValue) ...[
          const SizedBox(height: InkSpace.s4),
          InkButton.secondary(
            label: 'عرض المزيد',
            busy: page.loadingMore,
            onPressed: _onLoadMore,
          ),
        ],
      ],
    );
  }

  Widget _portionsStep(BuildContext context, ExchangeFood f) {
    final t = context.type;
    final c = context.ink;
    final g = f.macros();
    return InkSheetScaffold(
      title: f.name,
      subtitle: [
        if ((f.householdMeasure ?? '').isNotEmpty)
          'الحصة: ${f.householdMeasure}',
        if (!f.isMine && f.ownerName != null) 'من ${f.ownerName}',
      ].join(' · '),
      secondary: InkButton.secondary(
        label: 'رجوع',
        onPressed: () => setState(() => _chosen = null),
      ),
      primary: InkButton(
        label: 'أضف إلى ${widget.label}',
        expand: true,
        busy: _busy,
        onPressed: () => launchInk(context, _add),
      ),
      children: [
        InkStepper(
          label: 'عدد الحصص',
          unit: 'حصة',
          value: _portions,
          step: 0.5,
          min: 0.5,
          max: 10,
          decimals: 1,
          onChanged: (v) => setState(() => _portions = v ?? 1),
        ),
        const SizedBox(height: InkSpace.s4),
        Row(
          children: [
            Text('${(g.kcal * _portions).round()} سعرة', style: t.number),
            const SizedBox(width: InkSpace.s3),
            Expanded(
              child: MacroDots(
                grams: MacroGrams(
                  carb: g.carb * _portions,
                  protein: g.protein * _portions,
                  fat: g.fat * _portions,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: InkSpace.s3),
        Text(
          'تُحفظ في الخطة نسخة من الصنف بقيمه الحالية، '
          'فلا تتغير الخطة إن عُدّل الصنف لاحقًا.',
          style: t.caption.copyWith(color: c.inkMuted),
        ),
      ],
    );
  }
}
