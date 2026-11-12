import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/helper_drink.dart';
import '../../providers/drink_supplement_providers.dart';
import '../../theme/tokens.dart';
import '../../ui/arabic_text.dart';
import '../../ui/buttons.dart';
import '../../ui/dialogs.dart';
import '../../ui/fields.dart';
import '../../ui/page.dart';
import '../../ui/panel.dart';
import '../../ui/states.dart';
import '../../ui/ui_strings.dart';
import 'drink_form_screen.dart';

/// The helper-drinks bank: drinks a plan can recommend, each with when to
/// take it. Searchable by name. Page pattern: List / Index.
class DrinksBankScreen extends ConsumerStatefulWidget {
  const DrinksBankScreen({super.key});

  @override
  ConsumerState<DrinksBankScreen> createState() => _DrinksBankScreenState();
}

class _DrinksBankScreenState extends ConsumerState<DrinksBankScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _create() => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const DrinkFormScreen()));

  void _edit(HelperDrink drink) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => DrinkFormScreen(existing: drink)),
  );

  Future<void> _delete(HelperDrink drink) async {
    final confirmed = await confirmDestructive(
      context,
      title: 'حذف مشروب «${drink.name}»؟',
      body: 'يُزال من الخطط التي يظهر فيها. لا يمكن التراجع عن هذا الإجراء.',
      confirmLabel: 'حذف المشروب',
    );
    if (!confirmed || !mounted) return;
    await runWithFeedback(
      context,
      () => ref.read(helperDrinkListProvider.notifier).delete(drink.id),
      success: 'حُذف مشروب ${drink.name}.',
      failure: UiStrings.deleteFailed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final drinks = ref.watch(helperDrinkListProvider);
    final m = context.metrics;
    return AppPage(
      onRefresh: () => ref.read(helperDrinkListProvider.notifier).refresh(),
      header: PageHeader(
        title: 'المشروبات المساعدة',
        subtitle: 'مشروبات الخطة وتوقيتها',
        actions: [
          AppButton(label: 'مشروب جديد', icon: Icons.add, onPressed: _create),
        ],
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsetsDirectional.only(bottom: m.s4),
            child: SearchField(
              controller: _search,
              semanticLabel: 'بحث في المشروبات بالاسم',
              hint: 'ابحث باسم المشروب',
              onChanged: (_) => setState(() {}),
            ),
          ),
        ),
        AsyncSliverPanel<HelperDrink>(
          value: drinks,
          query: _search.text,
          filter: (all) => [
            for (final d in all)
              if (ArabicText.matches(d.name, _search.text)) d,
          ],
          onClearQuery: () => setState(_search.clear),
          onRetry: () => ref.read(helperDrinkListProvider.notifier).refresh(),
          skeletonLeading: false,
          empty: StateMessage(
            icon: Icons.local_drink_outlined,
            title: 'لا مشروبات مساعدة بعد',
            body:
                'المشروبات تُحفظ هنا مرة واحدة بمكوّناتها وتوقيتها، ثم تُختار منها لكل خطة.',
            action: AppButton.secondary(
              label: 'إضافة أول مشروب',
              icon: Icons.add,
              onPressed: _create,
            ),
          ),
          itemBuilder: (context, drink) => AppListRow(
            key: ValueKey(drink.id),
            title: drink.name,
            subtitle: drink.timing,
            showChevron: false,
            onTap: () => _edit(drink),
            menu: RowMenu(
              tooltip: 'خيارات مشروب ${drink.name}',
              items: [
                RowMenuItem(
                  label: 'تعديل المشروب',
                  icon: Icons.edit_outlined,
                  onSelected: () => _edit(drink),
                ),
                RowMenuItem(
                  label: 'حذف المشروب',
                  icon: Icons.delete_outline,
                  destructive: true,
                  onSelected: () => _delete(drink),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
