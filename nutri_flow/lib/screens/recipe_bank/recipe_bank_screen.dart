import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/meal_type.dart';
import '../../models/recipe.dart';
import '../../providers/recipe_providers.dart';
import '../../theme/tokens.dart';
import '../../ui/buttons.dart';
import '../../ui/dialogs.dart';
import '../../ui/fields.dart';
import '../../ui/page.dart';
import '../../ui/panel.dart';
import '../../ui/states.dart';
import '../../ui/ui_strings.dart';
import 'recipe_form_screen.dart';

/// The recipe bank: every recipe a plan's days are built from, searchable
/// by name or tag and filtered by meal type. Page pattern: List / Index.
class RecipeBankScreen extends ConsumerStatefulWidget {
  const RecipeBankScreen({super.key});

  @override
  ConsumerState<RecipeBankScreen> createState() => _RecipeBankScreenState();
}

class _RecipeBankScreenState extends ConsumerState<RecipeBankScreen> {
  // The filter lives in a provider, so it survives leaving the bank; the
  // field starts from it.
  late final _search = TextEditingController(
    text: ref.read(recipeBankFilterProvider).query,
  );

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _setQuery(String q) => ref
      .read(recipeBankFilterProvider.notifier)
      .update((s) => s.copyWith(query: q));

  void _clearQuery() {
    _search.clear();
    _setQuery('');
  }

  void _setType(MealType? type) => ref
      .read(recipeBankFilterProvider.notifier)
      .update(
        (s) => type == null
            ? s.copyWith(clearMealType: true)
            : s.copyWith(mealType: type),
      );

  void _create() => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const RecipeFormScreen()));

  void _edit(Recipe recipe) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => RecipeFormScreen(existing: recipe)),
  );

  Future<void> _delete(Recipe recipe) async {
    final confirmed = await confirmDestructive(
      context,
      title: 'حذف وصفة «${recipe.name}»؟',
      body:
          'تُفصل عن الوجبات التي تستخدمها في الخطط. لا يمكن التراجع عن هذا الإجراء.',
      confirmLabel: 'حذف الوصفة',
    );
    if (!confirmed || !mounted) return;
    await runWithFeedback(
      context,
      () => ref.read(recipeListProvider.notifier).deleteRecipe(recipe.id),
      success: 'حُذفت وصفة ${recipe.name}.',
      failure: UiStrings.deleteFailed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final recipes = ref.watch(recipeListProvider);
    final filter = ref.watch(recipeBankFilterProvider);
    final filtered = ref.watch(filteredRecipesProvider).valueOrNull ?? [];
    final m = context.metrics;

    // Nothing of the chosen type, with no search typed: say so, and offer
    // the whole bank back instead of an empty "no results for «»".
    final type = filter.mealType;
    final typeIsEmpty =
        type != null &&
        filter.query.trim().isEmpty &&
        (recipes.valueOrNull?.isNotEmpty ?? false) &&
        filtered.isEmpty;

    return AppPage(
      onRefresh: () => ref.read(recipeListProvider.notifier).refresh(),
      header: PageHeader(
        title: 'الوصفات',
        subtitle: 'وجبات تُختار منها أيام الخطة',
        actions: [
          AppButton(label: 'وصفة جديدة', icon: Icons.add, onPressed: _create),
        ],
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsetsDirectional.only(bottom: m.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: m.s3,
              children: [
                SearchField(
                  controller: _search,
                  semanticLabel: 'بحث في الوصفات بالاسم أو الوسم',
                  hint: 'ابحث بالاسم أو الوسم',
                  onChanged: _setQuery,
                ),
                ChoiceChipRow<MealType?>(
                  options: [
                    (null, 'الكل'),
                    for (final t in MealType.values) (t, t.labelAr),
                  ],
                  selected: type,
                  onChanged: _setType,
                ),
              ],
            ),
          ),
        ),
        if (typeIsEmpty)
          SliverPanelBox(
            child: StateMessage(
              icon: Icons.filter_list_off_outlined,
              title: 'لا وصفات من نوع «${type.labelAr}»',
              body: 'تظهر هنا وصفات هذا النوع عند إضافتها إلى البنك.',
              action: AppButton.secondary(
                label: 'عرض كل الوصفات',
                onPressed: () => _setType(null),
              ),
            ),
          )
        else
          AsyncSliverPanel<Recipe>(
            value: recipes,
            query: filter.query,
            filter: (_) => filtered,
            onClearQuery: _clearQuery,
            onRetry: () => ref.read(recipeListProvider.notifier).refresh(),
            empty: StateMessage(
              icon: Icons.restaurant_menu_outlined,
              title: 'لا وصفات بعد',
              body:
                  'الوصفات تُحفظ هنا مرة واحدة، ثم تُختار منها وجبات أيام كل خطة.',
              action: AppButton.secondary(
                label: 'إضافة أول وصفة',
                icon: Icons.add,
                onPressed: _create,
              ),
            ),
            itemBuilder: (context, recipe) => AppListRow(
              key: ValueKey(recipe.id),
              leading: ImageThumb(url: recipe.imageUrl),
              title: recipe.name,
              subtitle: [
                recipe.mealType.labelAr,
                _ingredientCount(recipe.ingredients.length),
              ].join(' · '),
              showChevron: false,
              onTap: () => _edit(recipe),
              menu: RowMenu(
                tooltip: 'خيارات وصفة ${recipe.name}',
                items: [
                  RowMenuItem(
                    label: 'تعديل الوصفة',
                    icon: Icons.edit_outlined,
                    onSelected: () => _edit(recipe),
                  ),
                  RowMenuItem(
                    label: 'حذف الوصفة',
                    icon: Icons.delete_outline,
                    destructive: true,
                    onSelected: () => _delete(recipe),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// "بلا مكوّنات", "مكوّن واحد", "مكوّنان", "5 مكوّنات", "12 مكوّنًا".
String _ingredientCount(int n) => switch (n) {
  0 => 'بلا مكوّنات',
  1 => 'مكوّن واحد',
  2 => 'مكوّنان',
  >= 3 && <= 10 => '$n مكوّنات',
  _ => '$n مكوّنًا',
};
