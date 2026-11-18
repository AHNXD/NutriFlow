import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/core/text/fold.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/data/providers/drink_supplement_providers.dart';
import 'package:nutri_flow/data/providers/exchange_food_providers.dart';
import 'package:nutri_flow/data/providers/food_list_providers.dart';
import 'package:nutri_flow/data/providers/recipe_providers.dart';
import 'package:nutri_flow/data/providers/tips_providers.dart';
import 'package:nutri_flow/data/repositories/exchange_food_repository.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/routing/library_kind.dart';
import 'package:nutri_flow/routing/routes.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/food/exchange_groups.dart';
import 'package:nutri_flow/widgets/food/food_sheets.dart';
import 'package:nutri_flow/widgets/food/food_tab.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// The bank's two tabs: everyone's public foods, and the caller's own.

/// Pattern: List / Index (grid view). Two tabs — public foods (with their
/// owner, and "Save to my bank") and my bank — under one search that
/// matches a food's name or its dietitian's; sticky group chips filter
/// both. The other libraries plans draw on sit in a strip above.
class FoodBankScreen extends ConsumerStatefulWidget {
  const FoodBankScreen({super.key, this.initialTab = FoodTab.mine});

  final FoodTab initialTab;

  @override
  ConsumerState<FoodBankScreen> createState() => _FoodBankScreenState();
}

const _place = 'bank';

class _FoodBankScreenState extends ConsumerState<FoodBankScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  ExchangeGroup? _group;
  late FoodTab _tab = widget.initialTab;

  @override
  void initState() {
    super.initState();
    final q = ref.read(foodQueryProvider(_place));
    _search.text = q.text;
    _group = q.group;
  }

  /// One group for both tabs: my bank filters what it holds; the public
  /// tab asks the server, so its chips cover every page.
  void _setGroup(ExchangeGroup? group) {
    setState(() => _group = group);
    final q = ref.read(foodQueryProvider(_place));
    if (q.group != group) {
      ref.read(foodQueryProvider(_place).notifier).state = q.copyWith(
        group: () => group,
      );
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String text) {
    setState(() {}); // my bank filters as you type
    _debounce?.cancel();
    _debounce = Timer(const InkMotion().change, () {
      if (!mounted) return;
      final q = ref.read(foodQueryProvider(_place));
      ref.read(foodQueryProvider(_place).notifier).state = q.copyWith(
        text: text.trim(),
      );
    });
  }

  /// Empties the search everywhere it lives: the field, any keystroke
  /// still waiting to be applied, and the query the public tab runs.
  void _clearSearch() {
    _debounce?.cancel();
    _search.clear();
    final q = ref.read(foodQueryProvider(_place));
    if (q.text.isNotEmpty) {
      ref.read(foodQueryProvider(_place).notifier).state = q.copyWith(text: '');
    }
  }

  /// Pull to refresh. Both tabs say a failed reload in their own error
  /// state (with a retry), so here the failure is only kept from escaping
  /// the refresh indicator as an uncaught error.
  Future<void> _refresh() async {
    if (_tab == FoodTab.mine) {
      await ref.read(exchangeFoodListProvider.notifier).refresh();
      return;
    }
    try {
      ref.invalidate(publicFoodsProvider(_place));
      await ref.read(publicFoodsProvider(_place).future);
    } on Exception catch (e, s) {
      debugLog('food bank: refresh failed: $e\n$s');
    }
  }

  Future<void> _loadMore() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await ref.read(publicFoodsProvider(_place).notifier).loadMore();
    } on Exception catch (e, s) {
      debugLog('food bank: load more failed: $e\n$s');
      _tell(messenger, 'تعذّر تحميل المزيد. ${describeError(e)}');
    }
  }

  void _tell(ScaffoldMessengerState? messenger, String message) => messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final query = ref.watch(foodQueryProvider(_place));
    final mineAsync = ref.watch(exchangeFoodListProvider);
    final publicAsync = _tab == FoodTab.public
        ? ref.watch(publicFoodsProvider(_place))
        : null;
    final foods = switch (_tab) {
      FoodTab.mine => mineAsync,
      FoodTab.public => publicAsync!.whenData((p) => p.items),
    };
    final all = foods.valueOrNull ?? const <ExchangeFood>[];
    // Public results are already searched (and grouped) on the server.
    final shown = _tab == FoodTab.public
        ? all
        : [
            for (final f in all)
              if ((_group == null ||
                      f.allocations.any((a) => a.group == _group)) &&
                  Fold.matches(f.name, _search.text))
                f,
          ];
    // Per-group counts are known only for my bank; the public tab holds
    // a page, and its total is in the eyebrow.
    final counted = foods.hasValue && _tab == FoodTab.mine;
    final c = context.ink;
    final width = MediaQuery.sizeOf(context).width;
    final cols = switch (sizeClassOf(width)) {
      SizeClass.compact => largeText(context) ? 1 : 2,
      SizeClass.medium => 3,
      SizeClass.expanded => 4,
    };
    final scale = MediaQuery.textScalerOf(context).scale(1);

    return InkRootPage(
      title: 'بنك الأطعمة',
      eyebrow: foods.hasValue
          ? l10n.items(
              _tab == FoodTab.public
                  ? publicAsync!.requireValue.total
                  : all.length,
            )
          : null,
      max: InkSpace.maxWide,
      onRefresh: _refresh,
      slivers: [
        const SliverToBoxAdapter(
          child: InkWidth(
            max: InkSpace.maxWide,
            padded: false,
            child: _LibraryStrip(),
          ),
        ),
        SliverInkWidth(
          max: InkSpace.maxWide,
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(top: InkSpace.s5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InkSegmented<FoodTab>(
                    semanticLabel: 'أي الأطعمة',
                    segments: const [
                      (FoodTab.public, 'عام'),
                      (FoodTab.mine, 'بنكي'),
                    ],
                    selected: _tab,
                    onChanged: (t) => setState(() => _tab = t),
                  ),
                  const SizedBox(height: InkSpace.s3),
                  InkSearchField(
                    controller: _search,
                    hint:
                        _tab == FoodTab.public && query.by == FoodSearchBy.owner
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
                          ref.read(foodQueryProvider(_place).notifier).state =
                              query.copyWith(by: by),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        SliverPersistentHeader(
          pinned: true,
          delegate: _ChipsHeader(
            extent: 40 * scale.clamp(1.0, 2.0) + InkSpace.s3 * 2,
            background: c.canvas,
            child: InkWidth(
              max: InkSpace.maxWide,
              padded: false,
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  vertical: InkSpace.s3,
                ),
                child: InkChipRow(
                  children: [
                    InkChip(
                      label: 'الكل',
                      selected: _group == null,
                      count: counted ? all.length : null,
                      onTap: () => _setGroup(null),
                    ),
                    for (final g in ExchangeGroup.values)
                      InkChip(
                        label: g.label(l10n),
                        leadingDot: groupColor(g, c),
                        selected: _group == g,
                        count: counted
                            ? all
                                  .where(
                                    (f) =>
                                        f.allocations.any((a) => a.group == g),
                                  )
                                  .length
                            : null,
                        onTap: () => _setGroup(g),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        SliverInkWidth(
          max: InkSpace.maxWide,
          sliver: switch (foods) {
            AsyncError(:final error) when !foods.hasValue => SliverToBoxAdapter(
              child: InkErrorInline(
                title: 'تعذّر تحميل الأصناف',
                error: error,
                onRetry: () => _tab == FoodTab.public
                    ? ref.invalidate(publicFoodsProvider(_place))
                    : ref.invalidate(exchangeFoodListProvider),
              ),
            ),
            _ when !foods.hasValue => SliverGrid.count(
              crossAxisCount: cols,
              mainAxisSpacing: InkSpace.s3,
              crossAxisSpacing: InkSpace.s3,
              childAspectRatio: 0.82 / scale.clamp(1.0, 1.6),
              children: [
                for (var i = 0; i < 4; i++)
                  const DelayedReveal(
                    child: Skeleton(radius: InkSpace.cardRadius),
                  ),
              ],
            ),
            _
                when all.isEmpty &&
                    _tab == FoodTab.public &&
                    query.text.isNotEmpty =>
              SliverToBoxAdapter(
                child: InkEmpty(
                  line: 'لا نتائج لـ «${query.text}».',
                  actionLabel: 'مسح البحث',
                  actionIcon: InkIcons.close,
                  onAction: () => setState(_clearSearch),
                ),
              ),
            _ when all.isEmpty && _tab == FoodTab.public && _group == null =>
              const SliverToBoxAdapter(
                child: InkEmpty(line: 'لم يشارك أحد أصنافًا بعد.'),
              ),
            _ when all.isEmpty && _tab == FoodTab.mine => SliverToBoxAdapter(
              child: InkEmpty(
                line: 'بنكك فارغ. أضف صنفًا، أو احفظ أصنافًا من «عام».',
                actionLabel: 'أضف أول صنف',
                onAction: () => unawaited(openNewFood(context)),
              ),
            ),
            _ when shown.isEmpty => SliverToBoxAdapter(
              child: InkEmpty(
                line: 'لا أصناف هنا.',
                actionLabel: 'عرض الكل',
                actionIcon: InkIcons.close,
                onAction: () {
                  setState(_clearSearch);
                  _setGroup(null);
                },
              ),
            ),
            _ => SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                mainAxisSpacing: InkSpace.s3,
                crossAxisSpacing: InkSpace.s3,
                mainAxisExtent: 96 + 156 * scale.clamp(1.0, 2.2),
              ),
              itemCount: shown.length,
              itemBuilder: (context, i) => _FoodCard(
                food: shown[i],
                onSave: _tab == FoodTab.public
                    ? () => unawaited(
                        saveFoodToMyBank(context, ref, _place, shown[i]),
                      )
                    : null,
              ),
            ),
          },
        ),
        if (_tab == FoodTab.public &&
            (publicAsync?.valueOrNull?.hasMore ?? false))
          SliverInkWidth(
            max: InkSpace.maxWide,
            sliver: SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(top: InkSpace.s4),
                child: InkButton.secondary(
                  label: 'عرض المزيد',
                  busy: publicAsync!.requireValue.loadingMore,
                  onPressed: () => unawaited(_loadMore()),
                ),
              ),
            ),
          ),
        const SliverToBoxAdapter(
          child: SizedBox(height: InkSpace.navClearance),
        ),
      ],
    );
  }
}

class _ChipsHeader extends SliverPersistentHeaderDelegate {
  _ChipsHeader({
    required this.extent,
    required this.background,
    required this.child,
  });

  final double extent;
  final Color background;
  final Widget child;

  @override
  double get minExtent => extent;
  @override
  double get maxExtent => extent;

  @override
  bool shouldRebuild(_ChipsHeader old) => true;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) =>
      ColoredBox(color: background, child: child);
}

class _FoodCard extends StatelessWidget {
  const _FoodCard({required this.food, this.onSave});

  final ExchangeFood food;

  /// Public foods: "Save to my bank".
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final g = food.macros();
    final measure =
        food.householdMeasure ??
        switch (food.grams) {
          final grams? => '${Format.num(grams)} غ',
          null => '',
        };
    final owner = food.isMine ? null : food.ownerName;
    return Semantics(
      button: true,
      label: [
        [
          '${food.name}. ${g.kcal.round()} سعرة للحصة',
          if (measure.isNotEmpty) measure,
        ].join('، '),
        if (owner != null) 'من $owner',
        // Hidden: the owner still sees it, nobody else does.
        if (food.isMine && food.visibility == FoodVisibility.public)
          if (food.hidden) 'مخفي من المسؤول' else 'عام',
        if (food.isSaved) 'محفوظ في بنكك',
      ].join('. '),
      excludeSemantics: true,
      child: Material(
        color: c.surface,
        shape: const RoundedRectangleBorder(borderRadius: InkSpace.cardRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => unawaited(showFoodSheet(context, food)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GroupArt(group: mainGroup(food), radius: BorderRadius.zero),
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.all(InkSpace.s3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        food.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyStrong,
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text('${g.kcal.round()}', style: t.number),
                          const SizedBox(width: InkSpace.s1),
                          Flexible(
                            child: Text(
                              measure.isEmpty ? 'سعرة/حصة' : 'سعرة/$measure',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.caption.copyWith(color: c.inkMuted),
                            ),
                          ),
                        ],
                      ),
                      if (owner != null)
                        Text(
                          owner,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.caption.copyWith(color: c.inkMuted),
                        )
                      else if (food.visibility == FoodVisibility.public)
                        Row(
                          children: [
                            InkIcon(
                              food.hidden ? InkIcons.eyeOff : InkIcons.globe,
                              size: InkSpace.iconSmall,
                              color: c.inkMuted,
                            ),
                            const SizedBox(width: InkSpace.s1),
                            Flexible(
                              child: Text(
                                food.hidden ? 'مخفي من المسؤول' : 'عام',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.caption.copyWith(color: c.inkMuted),
                              ),
                            ),
                          ],
                        ),
                      const Spacer(),
                      Row(
                        children: [
                          Expanded(child: MacroDots(grams: g)),
                          if (onSave case final save?)
                            SaveFoodButton(saved: food.isSaved, onSave: save),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The other libraries plans draw on, with their counts.
class _LibraryStrip extends ConsumerWidget {
  const _LibraryStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    int? n(AsyncValue<List<Object?>> v) => v.valueOrNull?.length;
    final entries = [
      (LibraryKind.recipes, n(ref.watch(recipeListProvider))),
      (LibraryKind.drinks, n(ref.watch(helperDrinkListProvider))),
      (LibraryKind.supplements, n(ref.watch(supplementListProvider))),
      (LibraryKind.tips, n(ref.watch(tipListProvider))),
      (LibraryKind.messages, n(ref.watch(motivationalMessageListProvider))),
      (LibraryKind.foodLists, n(ref.watch(foodListProvider))),
    ];
    final t = context.type;
    final c = context.ink;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: InkSpace.gutter,
      ),
      child: Row(
        children: [
          for (final (kind, count) in entries) ...[
            InkTile.card(
              onTap: () => unawaited(openLibrary(context, kind)),
              padding: const EdgeInsetsDirectional.fromSTEB(
                InkSpace.s3,
                InkSpace.s3,
                InkSpace.s4,
                InkSpace.s3,
              ),
              semanticLabel: '${kind.title}${count == null ? '' : '، $count'}',
              child: ExcludeSemantics(
                child: Row(
                  children: [
                    InkIcon(kind.icon, size: InkSpace.iconSmall),
                    const SizedBox(width: InkSpace.s2),
                    Text(kind.title, style: t.captionStrong),
                    if (count != null) ...[
                      const SizedBox(width: InkSpace.s2),
                      Text(
                        '$count',
                        style: t.numberSmall.copyWith(color: c.inkMuted),
                      ),
                    ],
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
