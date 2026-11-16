import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/food_list_item.dart';
import '../../../models/helper_drink.dart';
import '../../../models/meal_type.dart';
import '../../../models/recipe.dart';
import '../../../models/supplement.dart';
import '../../../models/tip.dart';
import '../../../providers/drink_supplement_providers.dart';
import '../../../providers/food_list_providers.dart';
import '../../../providers/recipe_providers.dart';
import '../../../providers/tips_providers.dart';
import '../../components/buttons.dart';
import '../../components/controls.dart';
import '../../components/ink_icon.dart';
import '../../components/list_editors.dart';
import '../../components/page.dart';
import '../../components/states.dart';
import '../../icons/ink_icons.dart';
import '../../theme/ink_tokens.dart';
import '../../util/format.dart';
import 'library_forms.dart';

/// The libraries a plan draws on, besides the exchange foods.
enum LibraryKind {
  recipes('الوصفات', 'وصفة', InkIcons.recipes, 'وجبات تُختار منها أيام الخطة'),
  drinks('المشروبات', 'مشروب', InkIcons.drink, 'مشروبات مساعدة بتوقيتها'),
  supplements(
    'المكملات',
    'مكمّل',
    InkIcons.pill,
    'بجرعاتها وتوقيتها الافتراضي',
  ),
  tips('النصائح', 'نصيحة', InkIcons.tip, 'رسالة الختام في آخر الخطة'),
  messages('الرسائل', 'رسالة', InkIcons.quote, 'عنوان كل يوم في الخطة'),
  foodLists(
    'المسموح والممنوع',
    'صنف',
    InkIcons.listChecks,
    'قوائم الأصناف لكل خطة',
  );

  const LibraryKind(this.title, this.noun, this.icon, this.line);
  final String title;
  final String noun;
  final InkIcons icon;
  final String line;
}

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
  const LibraryScreen({super.key, required this.kind});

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
                    r.mealType.labelAr,
                    if (r.ingredients.isNotEmpty)
                      ingredientSummary(r.ingredients, max: 3),
                  ].join(' · '),
                  search: '${r.name} ${r.tags.join(' ')}',
                  bucket: r.mealType.value,
                  thumb: r.imageUrl,
                  edit: () => showRecipeForm(context, existing: r),
                ),
            ],
          ),
          [for (final t in MealType.values) (t.value, t.labelAr)],
          () => showRecipeForm(context),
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
                    if ((d.timing ?? '').isNotEmpty) d.timing!,
                    if (d.ingredients.isNotEmpty)
                      ingredientSummary(d.ingredients, max: 3),
                  ].join(' · '),
                  search: d.name,
                  edit: () => showDrinkForm(context, existing: d),
                ),
            ],
          ),
          const [],
          () => showDrinkForm(context),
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
                  edit: () => showSupplementForm(context, existing: s),
                ),
            ],
          ),
          const [],
          () => showSupplementForm(context),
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
                  subtitle: tip.category.labelAr,
                  search: '${tip.text} ${tip.category.labelAr}',
                  bucket: tip.category.value,
                  quote: true,
                  edit: () => showTipForm(context, existing: tip),
                ),
            ],
          ),
          [for (final c in TipCategory.values) (c.value, c.labelAr)],
          () => showTipForm(context),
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
                  edit: () => showMessageForm(context, existing: m),
                ),
            ],
          ),
          const [],
          () => showMessageForm(context),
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
                    edit: () => showFoodListForm(context, existing: i),
                  ),
            ],
          ),
          const [],
          () => showFoodListForm(context, type: _listType),
          () => ref.invalidate(foodListProvider),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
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
                SliverSafeArea(
                  bottom: false,
                  sliver: const SliverToBoxAdapter(child: InkTopBar()),
                ),
                SliverInkWidth(
                  sliver: SliverList.list(
                    children: [
                      Text(
                        value.hasValue ? '${items.length} · ${k.line}' : k.line,
                        style: t.captionStrong.copyWith(color: c.inkMuted),
                      ),
                      Semantics(
                        header: true,
                        child: Text(k.title, style: t.title),
                      ),
                      const SizedBox(height: InkSpace.s4),
                      if (k == LibraryKind.foodLists) ...[
                        InkSegmented<FoodListType>(
                          segments: [
                            for (final x in FoodListType.values) (x, x.labelAr),
                          ],
                          selected: _listType,
                          onChanged: (v) => setState(() => _listType = v),
                        ),
                        const SizedBox(height: InkSpace.s3),
                      ],
                      InkSearchField(
                        controller: _search,
                        hint: 'ابحث في ${k.title}',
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
                              label: 'الكل',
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
                            title: 'تعذّر تحميل ${k.title}',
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
                              ? 'قائمة ${_listType.labelAr} فارغة.'
                              : 'لا ${k.title} بعد.',
                        ),
                        _ when shown.isEmpty => InkEmpty(
                          line: 'لا نتائج.',
                          actionLabel: 'عرض الكل',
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
                        ? 'إضافة إلى ${_listType.labelAr}'
                        : 'إضافة ${k.noun}',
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
                label:
                    '${i.title}${i.subtitle == null ? '' : '. ${i.subtitle}'}. تعديل',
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
                        if (i.thumb != null) ...[
                          ClipRRect(
                            borderRadius: InkSpace.innerRadius,
                            child: SizedBox.square(
                              dimension: 52,
                              child: Image.network(
                                i.thumb!,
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
                                i.quote ? '«${i.title}»' : i.title,
                                style: i.quote ? t.body : t.bodyStrong,
                              ),
                              if ((i.subtitle ?? '').isNotEmpty)
                                Text(
                                  i.subtitle!,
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
