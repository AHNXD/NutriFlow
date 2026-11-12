import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/exchange_food.dart';
import '../../providers/exchange_food_providers.dart';
import '../../theme/tokens.dart';
import '../../ui/arabic_text.dart';
import '../../ui/buttons.dart';
import '../../ui/dialogs.dart';
import '../../ui/fields.dart';
import '../../ui/page.dart';
import '../../ui/panel.dart';
import '../../ui/states.dart';
import '../../ui/ui_strings.dart';
import 'exchange_food_form_screen.dart';

/// The exchange bank: foods priced in exchanges rather than in recipes.
///
/// The recipe bank answers "what does the patient cook"; this answers "what
/// is this worth", which is what an exchange-based plan is assembled from.
/// Searchable by name. Page pattern: List / Index.
class ExchangeBankScreen extends ConsumerStatefulWidget {
  const ExchangeBankScreen({super.key});

  @override
  ConsumerState<ExchangeBankScreen> createState() => _ExchangeBankScreenState();
}

class _ExchangeBankScreenState extends ConsumerState<ExchangeBankScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _create() => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const ExchangeFoodFormScreen()),
  );

  void _edit(ExchangeFood food) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ExchangeFoodFormScreen(existing: food),
    ),
  );

  Future<void> _delete(ExchangeFood food) async {
    final confirmed = await confirmDestructive(
      context,
      title: 'حذف صنف «${food.name}»؟',
      confirmLabel: 'حذف الصنف',
    );
    if (!confirmed || !mounted) return;
    await runWithFeedback(
      context,
      () => ref.read(exchangeFoodListProvider.notifier).delete(food.id),
      success: 'حُذف صنف ${food.name}.',
      failure: UiStrings.deleteFailed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final foods = ref.watch(exchangeFoodListProvider);
    final m = context.metrics;
    return AppPage(
      onRefresh: () => ref.read(exchangeFoodListProvider.notifier).refresh(),
      header: PageHeader(
        title: 'بنك الحصص',
        subtitle: 'أصناف بمقاديرها وحصصها',
        actions: [
          AppButton(label: 'صنف جديد', icon: Icons.add, onPressed: _create),
        ],
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsetsDirectional.only(bottom: m.s4),
            child: SearchField(
              controller: _search,
              semanticLabel: 'بحث في بنك الحصص باسم الصنف',
              hint: 'ابحث باسم الصنف',
              onChanged: (_) => setState(() {}),
            ),
          ),
        ),
        AsyncSliverPanel<ExchangeFood>(
          value: foods,
          query: _search.text,
          filter: (all) => [
            for (final f in all)
              if (ArabicText.matches(f.name, _search.text)) f,
          ],
          onClearQuery: () => setState(_search.clear),
          onRetry: () => ref.read(exchangeFoodListProvider.notifier).refresh(),
          skeletonLeading: false,
          empty: StateMessage(
            icon: Icons.swap_horiz_outlined,
            title: 'لا أصناف في بنك الحصص بعد',
            body:
                'يُحفظ كل صنف هنا بمقياسه المنزلي وما يساويه من حصص، مثل: بيضتان = حصتا بروتين.',
            action: AppButton.secondary(
              label: 'إضافة أول صنف',
              icon: Icons.add,
              onPressed: _create,
            ),
          ),
          itemBuilder: (context, food) => AppListRow(
            key: ValueKey(food.id),
            title: food.name,
            subtitle: _meta(food),
            showChevron: false,
            onTap: () => _edit(food),
            menu: RowMenu(
              tooltip: 'خيارات صنف ${food.name}',
              items: [
                RowMenuItem(
                  label: 'تعديل الصنف',
                  icon: Icons.edit_outlined,
                  onSelected: () => _edit(food),
                ),
                RowMenuItem(
                  label: 'حذف الصنف',
                  icon: Icons.delete_outline,
                  destructive: true,
                  onSelected: () => _delete(food),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Two short lines: how it is measured ("نصف رغيف · 60 غ"), then what it
  /// is worth ("2 نشويات").
  String _meta(ExchangeFood f) {
    final measure = f.householdMeasure?.trim() ?? '';
    final grams = f.grams;
    return [
      [
        if (measure.isNotEmpty) measure,
        if (grams != null && grams > 0) '${grams.round()} غ',
      ].join(' · '),
      f.summaryAr,
    ].where((line) => line.isNotEmpty).join('\n');
  }
}
