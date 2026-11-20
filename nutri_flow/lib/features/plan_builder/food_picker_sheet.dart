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
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/food/food_sheets.dart';
import 'package:nutri_flow/widgets/food/food_tab.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// The most portions one item in a meal may hold, when it is added here
/// and when it is edited in the portion sheet (the database allows more;
/// a meal never needs it).
const maxItemPortions = 20.0;

const _place = 'picker';

/// Adds a food from either bank to one meal of a day, without leaving the
/// builder: the same Public / My bank tabs, search and "Save to my bank"
/// as the food bank; then how many portions.
///
/// With [group], the lists start limited to foods holding an exchange of
/// that group (searched on the server for public foods); a chip lifts the
/// limit.
Future<void> showFoodPicker(
  BuildContext context, {
  required String planId,
  required String planDayId,
  required MealType slot,
  required int sortOrder,
  String? dayMealId,
  String? label,
  ExchangeGroup? group,
}) {
  // Set before the sheet is built: a provider cannot change while the
  // tree builds, and the first search must already be the limited one.
  final query = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(foodQueryProvider(_place).notifier);
  if (query.state.group != group) {
    query.state = query.state.copyWith(group: () => group);
  }
  return showInkSheet<void>(
    context,
    fullHeight: true,
    builder: (_) => _FoodPicker(
      planId: planId,
      planDayId: planDayId,
      slot: slot,
      sortOrder: sortOrder,
      dayMealId: dayMealId,
      label: label ?? slot.label(AppLocalizations.of(context)),
    ),
  );
}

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
      ref.read(foodQueryProvider(_place).notifier).state = q.copyWith(
        text: text.trim(),
      );
    });
  }

  /// The next page of public foods. A failure is said, never dropped.
  void _onLoadMore() => launchInk(
    context,
    ref.read(publicFoodsProvider(_place).notifier).loadMore,
    failure: AppLocalizations.of(context).planBuilderLoadMoreFailed,
  );

  Future<void> _add() async {
    final food = _chosen;
    if (food == null || _busy) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    final l10n = AppLocalizations.of(context);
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
      success: l10n.planBuilderFoodAdded(food.name, widget.label),
      failure: l10n.planBuilderAddFailed,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
    final group = query.group;
    final shown = _tab == FoodTab.public
        ? all
        : [
            for (final f in all)
              if (Fold.matches(f.name, _search.text) &&
                  (group == null || f.allocations.any((a) => a.group == group)))
                f,
          ];
    return InkSheetScaffold(
      title: l10n.planBuilderFoodPickerTitle(widget.label),
      children: [
        InkSegmented<FoodTab>(
          semanticLabel: l10n.planBuilderWhichFoods,
          segments: [
            (FoodTab.public, l10n.labelPublic),
            (FoodTab.mine, l10n.planBuilderMyBank),
          ],
          selected: _tab,
          onChanged: (t) => setState(() => _tab = t),
        ),
        const SizedBox(height: InkSpace.s3),
        InkSearchField(
          controller: _search,
          inSheet: true,
          hint: _tab == FoodTab.public && query.by == FoodSearchBy.owner
              ? l10n.planBuilderSearchByDietitian
              : l10n.planBuilderSearchByFood,
          onChanged: _onSearch,
        ),
        if (_tab == FoodTab.public) ...[
          const SizedBox(height: InkSpace.s2),
          InkSegmented<FoodSearchBy>(
            semanticLabel: l10n.planBuilderSearchIn,
            segments: [
              (FoodSearchBy.food, l10n.planBuilderFoodName),
              (FoodSearchBy.owner, l10n.labelDietitianName),
            ],
            selected: query.by,
            onChanged: (by) =>
                ref.read(foodQueryProvider(_place).notifier).state = query
                    .copyWith(by: by),
          ),
        ],
        if (group != null) ...[
          const SizedBox(height: InkSpace.s3),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: InkChip(
              label: l10n.planBuilderGroupOnly(group.label(l10n)),
              selected: true,
              onTap: () => ref.read(foodQueryProvider(_place).notifier).state =
                  query.copyWith(group: () => null),
            ),
          ),
        ],
        const SizedBox(height: InkSpace.s4),
        switch (async) {
          AsyncError(:final error) when !async.hasValue => InkErrorInline(
            title: l10n.planBuilderFoodsLoadFailed,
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
                ? l10n.planBuilderNoResults(_search.text.trim())
                : group != null
                ? l10n.planBuilderNoGroupFoods(group.label(l10n))
                : _tab == FoodTab.public
                ? l10n.planBuilderNoPublicFoods
                : l10n.planBuilderMyBankEmpty,
          ),
          _ => InkGroup(
            children: [
              for (final f in shown)
                InkRow(
                  title: f.name,
                  subtitle: [
                    l10n.planBuilderKcalValue(f.macros().kcal.round()),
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
            label: l10n.actionShowMore,
            busy: page.loadingMore,
            onPressed: _onLoadMore,
          ),
        ],
      ],
    );
  }

  Widget _portionsStep(BuildContext context, ExchangeFood f) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final g = f.macros();
    return InkSheetScaffold(
      title: f.name,
      subtitle: [
        if ((f.householdMeasure ?? '').isNotEmpty)
          l10n.planBuilderPortionMeasure(f.householdMeasure!),
        if (!f.isMine && f.ownerName != null)
          l10n.planBuilderFromOwner(f.ownerName!),
      ].join(' · '),
      secondary: InkButton.secondary(
        label: l10n.actionBack,
        onPressed: () => setState(() => _chosen = null),
      ),
      primary: InkButton(
        label: l10n.planBuilderAddTo(widget.label),
        expand: true,
        busy: _busy,
        onPressed: () => launchInk(context, _add),
      ),
      children: [
        InkStepper(
          label: l10n.planBuilderPortionsLabel,
          unit: l10n.planBuilderPortionUnit,
          value: _portions,
          step: 0.5,
          min: 0.5,
          max: maxItemPortions,
          decimals: 1,
          onChanged: (v) => setState(() => _portions = v ?? 1),
        ),
        const SizedBox(height: InkSpace.s4),
        Row(
          children: [
            Text(
              l10n.planBuilderKcalValue((g.kcal * _portions).round()),
              style: t.number,
            ),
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
          l10n.planBuilderSnapshotNote,
          style: t.caption.copyWith(color: c.inkMuted),
        ),
      ],
    );
  }
}
