import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/food_list_item.dart';
import 'package:nutri_flow/core/models/helper_drink.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/recipe.dart';
import 'package:nutri_flow/core/models/supplement.dart';
import 'package:nutri_flow/core/models/tip.dart';
import 'package:nutri_flow/core/text/fold.dart';
import 'package:nutri_flow/data/providers/drink_supplement_providers.dart';
import 'package:nutri_flow/data/providers/food_list_providers.dart';
import 'package:nutri_flow/data/providers/recipe_providers.dart';
import 'package:nutri_flow/data/providers/tips_providers.dart';
import 'package:nutri_flow/features/library/library_forms.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/routing/library_kind.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/list_editors.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/states.dart';

/// The libraries a plan draws on, besides the exchange foods.
/// One library row, whatever the kind: what to show, how to match search,
/// which filter bucket it falls in, and how to edit it.
class _Item {
  _Item({
    required this.title,
    required this.subtitle,
    required this.search,
    required this.edit,
    this.bucket,
    this.thumb,
    this.quote = false,
  });

  final String title;
  final String? subtitle;
  final String search;
  final VoidCallback edit;
  final String? bucket;
  final String? thumb;
  final bool quote;
}

/// Pattern: List / Index. Search, the kind's own filter, the rows in one
/// framed card, and the add action pinned in the bottom third.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({required this.kind, super.key});

  final LibraryKind kind;

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _search = TextEditingController();
  String? _bucket;

  /// Allowed / forbidden: which list is showing.
  FoodListType _listType = FoodListType.allowed;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  (AsyncValue<List<_Item>>, List<(String, String)>, VoidCallback, VoidCallback)
  _source() {
    final l10n = AppLocalizations.of(context);
    final k = widget.kind;
    switch (k) {
      case LibraryKind.recipes:
        final v = ref.watch(recipeListProvider);
        return (
          v.whenData(
            (list) => [
              for (final Recipe r in list)
                _Item(
                  title: r.name,
                  subtitle: [
                    r.mealType.label(l10n),
                    if (r.ingredients.isNotEmpty)
                      ingredientSummary(r.ingredients, max: 3),
                  ].join(' · '),
                  search: '${r.name} ${r.tags.join(' ')}',
                  bucket: r.mealType.value,
                  thumb: r.imageUrl,
                  edit: () => unawaited(showRecipeForm(context, existing: r)),
                ),
            ],
          ),
          [for (final t in MealType.values) (t.value, t.label(l10n))],
          () => unawaited(showRecipeForm(context)),
          () => ref.invalidate(recipeListProvider),
        );
      case LibraryKind.drinks:
        final v = ref.watch(helperDrinkListProvider);
        return (
          v.whenData(
            (list) => [
              for (final HelperDrink d in list)
                _Item(
                  title: d.name,
                  subtitle: [
                    if (d.timing case final timing? when timing.isNotEmpty)
                      timing,
                    if (d.ingredients.isNotEmpty)
                      ingredientSummary(d.ingredients, max: 3),
                  ].join(' · '),
                  search: d.name,
                  edit: () => unawaited(showDrinkForm(context, existing: d)),
                ),
            ],
          ),
          const [],
          () => unawaited(showDrinkForm(context)),
          () => ref.invalidate(helperDrinkListProvider),
        );
      case LibraryKind.supplements:
        final v = ref.watch(supplementListProvider);
        return (
          v.whenData(
            (list) => [
              for (final Supplement s in list)
                _Item(
                  title: s.name,
                  subtitle: [
                    s.defaultDose,
                    s.defaultTiming,
                  ].where((x) => (x ?? '').isNotEmpty).join(' · '),
                  search: s.name,
                  edit: () =>
                      unawaited(showSupplementForm(context, existing: s)),
                ),
            ],
          ),
          const [],
          () => unawaited(showSupplementForm(context)),
          () => ref.invalidate(supplementListProvider),
        );
      case LibraryKind.tips:
        final v = ref.watch(tipListProvider);
        return (
          v.whenData(
            (list) => [
              for (final Tip tip in list)
                _Item(
                  title: tip.text,
                  subtitle: tip.category.label(l10n),
                  search: '${tip.text} ${tip.category.label(l10n)}',
                  bucket: tip.category.value,
                  quote: true,
                  edit: () => unawaited(showTipForm(context, existing: tip)),
                ),
            ],
          ),
          [for (final c in TipCategory.values) (c.value, c.label(l10n))],
          () => unawaited(showTipForm(context)),
          () => ref.invalidate(tipListProvider),
        );
      case LibraryKind.messages:
        final v = ref.watch(motivationalMessageListProvider);
        return (
          v.whenData(
            (list) => [
              for (final m in list)
                _Item(
                  title: m.text,
                  subtitle: null,
                  search: m.text,
                  quote: true,
                  edit: () => unawaited(showMessageForm(context, existing: m)),
                ),
            ],
          ),
          const [],
          () => unawaited(showMessageForm(context)),
          () => ref.invalidate(motivationalMessageListProvider),
        );
      case LibraryKind.foodLists:
        final v = ref.watch(foodListProvider);
        return (
          v.whenData(
            (list) => [
              for (final FoodListItem i in list)
                if (i.listType == _listType)
                  _Item(
                    title: i.item,
                    subtitle: null,
                    search: '${i.item} ${i.category}',
                    bucket: i.category,
                    edit: () =>
                        unawaited(showFoodListForm(context, existing: i)),
                  ),
            ],
          ),
          const [],
          () => unawaited(showFoodListForm(context, type: _listType)),
          () => ref.invalidate(foodListProvider),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final k = widget.kind;
    final t = context.type;
    final c = context.ink;
    final (value, buckets, add, retry) = _source();
    final items = value.valueOrNull ?? const <_Item>[];
    final shown = [
      for (final i in items)
        if ((_bucket == null ||
                i.bucket == _bucket ||
                k == LibraryKind.foodLists) &&
            Fold.matches(i.search, _search.text))
          i,
    ];
    // Allowed/forbidden reads as categories, so it is grouped, not filtered.
    final grouped = k == LibraryKind.foodLists;

    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                const SliverSafeArea(
                  bottom: false,
                  sliver: SliverToBoxAdapter(child: InkTopBar()),
                ),
                SliverInkWidth(
                  sliver: SliverList.list(
                    children: [
                      Text(
                        value.hasValue
                            ? l10n.libraryEyebrow(
                                items.length,
                                k.description(l10n),
                              )
                            : k.description(l10n),
                        style: t.captionStrong.copyWith(color: c.inkMuted),
                      ),
                      Semantics(
                        header: true,
                        child: Text(k.label(l10n), style: t.title),
                      ),
                      const SizedBox(height: InkSpace.s4),
                      if (k == LibraryKind.foodLists) ...[
                        InkSegmented<FoodListType>(
                          segments: [
                            for (final x in FoodListType.values)
                              (x, x.label(l10n)),
                          ],
                          selected: _listType,
                          onChanged: (v) => setState(() => _listType = v),
                        ),
                        const SizedBox(height: InkSpace.s3),
                      ],
                      InkSearchField(
                        controller: _search,
                        hint: l10n.librarySearchHint(k.name),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
                if (buckets.isNotEmpty)
                  SliverToBoxAdapter(
                    child: InkWidth(
                      padded: false,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(
                          top: InkSpace.s3,
                        ),
                        child: InkChipRow(
                          children: [
                            InkChip(
                              label: l10n.labelAll,
                              selected: _bucket == null,
                              onTap: () => setState(() => _bucket = null),
                            ),
                            for (final (id, label) in buckets)
                              InkChip(
                                label: label,
                                selected: _bucket == id,
                                count: items
                                    .where((i) => i.bucket == id)
                                    .length,
                                onTap: () => setState(() => _bucket = id),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                SliverInkWidth(
                  sliver: SliverPadding(
                    padding: const EdgeInsetsDirectional.only(
                      top: InkSpace.s4,
                      bottom: InkSpace.s8,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: switch (value) {
                        AsyncError(:final error) when !value.hasValue =>
                          InkErrorInline(
                            title: l10n.libraryLoadFailed(k.name),
                            error: error,
                            onRetry: retry,
                          ),
                        _ when !value.hasValue => const DelayedReveal(
                          child: Column(
                            children: [
                              Skeleton(height: 64, radius: InkSpace.cardRadius),
                              SizedBox(height: InkSpace.s2),
                              Skeleton(height: 64, radius: InkSpace.cardRadius),
                              SizedBox(height: InkSpace.s2),
                              Skeleton(height: 64, radius: InkSpace.cardRadius),
                            ],
                          ),
                        ),
                        _ when items.isEmpty => InkEmpty(
                          line: k == LibraryKind.foodLists
                              ? l10n.libraryFoodListEmpty(_listType.name)
                              : l10n.libraryEmpty(k.name),
                        ),
                        _ when shown.isEmpty => InkEmpty(
                          line: l10n.libraryNoResults,
                          actionLabel: l10n.actionShowAll,
                          actionIcon: InkIcons.close,
                          onAction: () => setState(() {
                            _search.clear();
                            _bucket = null;
                          }),
                        ),
                        _ when grouped => _Grouped(items: shown),
                        _ => _Rows(items: shown),
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          // The add action, in the bottom third.
          DecoratedBox(
            decoration: BoxDecoration(
              color: c.canvas,
              border: Border(top: BorderSide(color: c.hairline)),
            ),
            child: SafeArea(
              top: false,
              child: InkWidth(
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    vertical: InkSpace.s3,
                  ),
                  child: InkButton(
                    label: k == LibraryKind.foodLists
                        ? l10n.libraryAddToList(_listType.name)
                        : l10n.libraryAddItem(k.name),
                    icon: InkIcons.plus,
                    expand: true,
                    onPressed: add,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Rows extends StatelessWidget {
  const _Rows({required this.items});

  final List<_Item> items;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final t = context.type;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: InkSpace.cardRadius,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            for (final (n, i) in items.indexed) ...[
              if (n > 0)
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: InkSpace.s4,
                  ),
                  child: Divider(color: c.hairline),
                ),
              Semantics(
                button: true,
                label: [
                  i.title,
                  if (i.subtitle case final sub? when sub.isNotEmpty) sub,
                  l10n.actionEdit,
                ].join('. '),
                excludeSemantics: true,
                child: InkWell(
                  borderRadius: InkSpace.cardRadius,
                  onTap: i.edit,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: InkSpace.s4,
                      vertical: InkSpace.s3,
                    ),
                    child: Row(
                      children: [
                        if (i.thumb case final thumb?) ...[
                          ClipRRect(
                            borderRadius: InkSpace.innerRadius,
                            child: SizedBox.square(
                              dimension: 52,
                              child: Image.network(
                                thumb,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    ColoredBox(color: c.sunken),
                              ),
                            ),
                          ),
                          const SizedBox(width: InkSpace.s3),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                i.quote ? l10n.libraryQuoted(i.title) : i.title,

                                style: i.quote ? t.body : t.bodyStrong,
                              ),
                              if (i.subtitle case final sub?
                                  when sub.isNotEmpty)
                                Text(
                                  sub,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.caption.copyWith(color: c.inkMuted),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: InkSpace.s2),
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
            ],
          ],
        ),
      ),
    );
  }
}

/// Allowed/forbidden items under their category headings.
class _Grouped extends StatelessWidget {
  const _Grouped({required this.items});

  final List<_Item> items;

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<_Item>>{};
    for (final i in items) {
      groups.putIfAbsent(i.bucket ?? '', () => []).add(i);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final e in groups.entries) ...[
          Padding(
            padding: const EdgeInsetsDirectional.only(
              top: InkSpace.s3,
              bottom: InkSpace.s2,
            ),
            child: Semantics(
              header: true,
              child: Text(e.key, style: context.type.section),
            ),
          ),
          _Rows(items: e.value),
        ],
      ],
    );
  }
}
