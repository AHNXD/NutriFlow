import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/exchange_food.dart';
import '../../../models/exchange_math.dart';
import '../../../providers/drink_supplement_providers.dart';
import '../../../providers/exchange_food_providers.dart';
import '../../../providers/food_list_providers.dart';
import '../../../providers/recipe_providers.dart';
import '../../../providers/tips_providers.dart';
import '../../components/controls.dart';
import '../../components/ink_icon.dart';
import '../../components/page.dart';
import '../../components/states.dart';
import '../../components/surfaces.dart';
import '../../icons/ink_icons.dart';
import '../../routes.dart';
import '../../theme/ink_tokens.dart';
import '../../util/format.dart';
import '../library/library_screen.dart';
import 'exchange_groups.dart';
import 'food_sheets.dart';

/// Pattern: List / Index (grid view). The exchange foods as a two-column
/// grid, filtered by sticky group chips; the other libraries plans draw on
/// sit in a strip above.
class FoodBankScreen extends ConsumerStatefulWidget {
  const FoodBankScreen({super.key});

  @override
  ConsumerState<FoodBankScreen> createState() => _FoodBankScreenState();
}

class _FoodBankScreenState extends ConsumerState<FoodBankScreen> {
  final _search = TextEditingController();
  ExchangeGroup? _group;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final foods = ref.watch(exchangeFoodListProvider);
    final all = foods.valueOrNull ?? const <ExchangeFood>[];
    final shown = [
      for (final f in all)
        if ((_group == null || f.allocations.any((a) => a.group == _group)) &&
            Fold.matches(f.name, _search.text))
          f,
    ];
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
      eyebrow: foods.hasValue ? Fmt.items(all.length) : null,
      max: InkSpace.maxWide,
      onRefresh: () => ref.read(exchangeFoodListProvider.notifier).refresh(),
      slivers: [
        SliverToBoxAdapter(
          child: InkWidth(
            max: InkSpace.maxWide,
            padded: false,
            child: const _LibraryStrip(),
          ),
        ),
        SliverInkWidth(
          max: InkSpace.maxWide,
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(top: InkSpace.s5),
              child: InkSearchField(
                controller: _search,
                hint: 'ابحث في الأصناف',
                onChanged: (_) => setState(() {}),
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
                      count: foods.hasValue ? all.length : null,
                      onTap: () => setState(() => _group = null),
                    ),
                    for (final g in ExchangeGroup.values)
                      InkChip(
                        label: g.labelAr,
                        leadingDot: groupColor(g, c),
                        selected: _group == g,
                        count: foods.hasValue
                            ? all
                                  .where(
                                    (f) =>
                                        f.allocations.any((a) => a.group == g),
                                  )
                                  .length
                            : null,
                        onTap: () => setState(() => _group = g),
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
                onRetry: () => ref.invalidate(exchangeFoodListProvider),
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
            _ when all.isEmpty => SliverToBoxAdapter(
              child: InkEmpty(
                line: 'بنك الأطعمة فارغ.',
                actionLabel: 'أضف أول صنف',
                onAction: () => openNewFood(context),
              ),
            ),
            _ when shown.isEmpty => SliverToBoxAdapter(
              child: InkEmpty(
                line: 'لا أصناف هنا.',
                actionLabel: 'عرض الكل',
                actionIcon: InkIcons.close,
                onAction: () => setState(() {
                  _search.clear();
                  _group = null;
                }),
              ),
            ),
            _ => SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                mainAxisSpacing: InkSpace.s3,
                crossAxisSpacing: InkSpace.s3,
                mainAxisExtent: 96 + 104 * scale.clamp(1.0, 2.2),
              ),
              itemCount: shown.length,
              itemBuilder: (context, i) => _FoodCard(food: shown[i]),
            ),
          },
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
  const _FoodCard({required this.food});

  final ExchangeFood food;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final g = food.macros();
    final measure =
        food.householdMeasure ??
        (food.grams == null ? '' : '${Fmt.num(food.grams!)} غ');
    return Semantics(
      button: true,
      label:
          '${food.name}. ${g.kcal.round()} سعرة للحصة${measure.isEmpty ? '' : '، $measure'}',
      excludeSemantics: true,
      child: Material(
        color: c.surface,
        shape: const RoundedRectangleBorder(borderRadius: InkSpace.cardRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showFoodSheet(context, food),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GroupArt(
                group: mainGroup(food),
                height: 96,
                radius: BorderRadius.zero,
              ),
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
                      const Spacer(),
                      MacroDots(grams: g),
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
              onTap: () => openLibrary(context, kind),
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
