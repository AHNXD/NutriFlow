import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../models/food_list_item.dart';
import '../../providers/food_list_providers.dart';
import '../../theme/tokens.dart';
import '../../ui/arabic_text.dart';
import '../../ui/buttons.dart';
import '../../ui/dialogs.dart';
import '../../ui/fields.dart';
import '../../ui/form_surfaces.dart';
import '../../ui/page.dart';
import '../../ui/panel.dart';
import '../../ui/states.dart';
import '../../ui/ui_strings.dart';

/// The allowed/forbidden bank: the foods a plan's two lists are picked
/// from, grouped by category. Searchable by food or category.
/// Page pattern: List / Index; the editor is a sheet (three short fields).
class FoodListsScreen extends ConsumerStatefulWidget {
  const FoodListsScreen({super.key});

  @override
  ConsumerState<FoodListsScreen> createState() => _FoodListsScreenState();
}

class _FoodListsScreenState extends ConsumerState<FoodListsScreen> {
  final _search = TextEditingController();
  FoodListType _type = FoodListType.allowed;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _open({FoodListItem? existing}) async {
    final saved = await showEditorSheet<FoodListItem>(
      context,
      builder: (_) => _FoodItemSheet(
        existing: existing,
        initialType: existing?.listType ?? _type,
      ),
    );
    if (saved == null || !mounted) return;
    // Show the list the food now lives in.
    setState(() => _type = saved.listType);
    showFeedback(
      context,
      existing == null
          ? 'أُضيف ${saved.item} إلى ${_listName(saved.listType)}.'
          : 'حُفظ ${saved.item}.',
    );
  }

  Future<void> _delete(FoodListItem item) async {
    final confirmed = await confirmDestructive(
      context,
      title: 'حذف صنف «${item.item}»؟',
      body:
          'يُزال من قوائم الخطط التي اختير فيها. لا يمكن التراجع عن هذا الإجراء.',
      confirmLabel: 'حذف الصنف',
    );
    if (!confirmed || !mounted) return;
    await runWithFeedback(
      context,
      () => ref.read(foodListProvider.notifier).delete(item.id),
      success: 'حُذف صنف ${item.item}.',
      failure: UiStrings.deleteFailed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bank = ref.watch(foodListProvider);
    final m = context.metrics;
    final all = bank.valueOrNull;
    String segment(FoodListType t, String label) {
      if (all == null) return label;
      return '$label (${all.where((i) => i.listType == t).length})';
    }

    return AppPage(
      onRefresh: () => ref.read(foodListProvider.notifier).refresh(),
      header: PageHeader(
        title: 'المسموح والممنوع',
        subtitle: 'قوائم الأصناف لكل خطة',
        actions: [
          AppButton(label: 'صنف جديد', icon: Icons.add, onPressed: _open),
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
                AppSegmented<FoodListType>(
                  expand: true,
                  segments: [
                    (
                      FoodListType.allowed,
                      segment(FoodListType.allowed, 'مسموح'),
                    ),
                    (
                      FoodListType.forbidden,
                      segment(FoodListType.forbidden, 'ممنوع'),
                    ),
                  ],
                  selected: _type,
                  onChanged: (t) => setState(() => _type = t),
                ),
                SearchField(
                  controller: _search,
                  semanticLabel: 'بحث في الأصناف بالاسم أو التصنيف',
                  hint: 'ابحث باسم الصنف أو التصنيف',
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ),
          ),
        ),
        _GroupedItems(
          value: bank,
          type: _type,
          query: _search.text,
          onClearQuery: () => setState(_search.clear),
          onRetry: () => ref.read(foodListProvider.notifier).refresh(),
          empty: StateMessage(
            icon: _type == FoodListType.allowed
                ? Icons.check_circle_outline
                : Icons.block_outlined,
            title: _type == FoodListType.allowed
                ? 'لا أصناف مسموحة بعد'
                : 'لا أصناف ممنوعة بعد',
            body:
                'يُحفظ كل صنف هنا مرة واحدة تحت تصنيفه، ثم يُختار منه في قائمة ${_listName(_type)} لكل خطة.',
            action: AppButton.secondary(
              label: _type == FoodListType.allowed
                  ? 'إضافة صنف مسموح'
                  : 'إضافة صنف ممنوع',
              icon: Icons.add,
              onPressed: _open,
            ),
          ),
          rowBuilder: (context, item) => AppListRow(
            key: ValueKey(item.id),
            title: item.item,
            showChevron: false,
            onTap: () => _open(existing: item),
            menu: RowMenu(
              tooltip: 'خيارات صنف ${item.item}',
              items: [
                RowMenuItem(
                  label: 'تعديل الصنف',
                  icon: Icons.edit_outlined,
                  onSelected: () => _open(existing: item),
                ),
                RowMenuItem(
                  label: 'حذف الصنف',
                  icon: Icons.delete_outline,
                  destructive: true,
                  onSelected: () => _delete(item),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// "المسموح" / "الممنوع", as the list is named in a sentence.
String _listName(FoodListType t) =>
    t == FoodListType.allowed ? 'المسموح' : 'الممنوع';

/// One list's foods, a framed panel per category under its heading, with
/// the same states as every list page: skeleton, error with retry, empty,
/// and no results with clear search.
class _GroupedItems extends StatelessWidget {
  const _GroupedItems({
    required this.value,
    required this.type,
    required this.query,
    required this.empty,
    required this.rowBuilder,
    required this.onRetry,
    required this.onClearQuery,
  });

  final AsyncValue<List<FoodListItem>> value;
  final FoodListType type;
  final String query;
  final Widget empty;
  final Widget Function(BuildContext context, FoodListItem item) rowBuilder;
  final VoidCallback onRetry;
  final VoidCallback onClearQuery;

  @override
  Widget build(BuildContext context) {
    return value.when(
      skipLoadingOnRefresh: true,
      loading: () => const SliverPanelBox(
        child: DelayedReveal(child: SkeletonRows(withLeading: false)),
      ),
      error: (error, _) => SliverPanelBox(
        child: ErrorMessage(error: error, onRetry: onRetry),
      ),
      data: (all) {
        final ofType = [
          for (final i in all)
            if (i.listType == type) i,
        ];
        if (ofType.isEmpty) return SliverPanelBox(child: empty);
        final shown = [
          for (final i in ofType)
            if (ArabicText.matches(i.item, query) ||
                ArabicText.matches(i.category, query))
              i,
        ];
        if (shown.isEmpty) {
          return SliverPanelBox(
            child: StateMessage(
              icon: Icons.search_off,
              title: UiStrings.noResultsFor(query.trim()),
              body: UiStrings.noResultsBody,
              action: AppButton.secondary(
                label: UiStrings.clearSearch,
                onPressed: onClearQuery,
              ),
            ),
          );
        }
        final byCategory = <String, List<FoodListItem>>{};
        for (final item in shown) {
          byCategory.putIfAbsent(item.category, () => []).add(item);
        }
        final categories = byCategory.keys.toList()..sort();
        final m = context.metrics;
        return SliverMainAxisGroup(
          slivers: [
            for (final (i, category) in categories.indexed) ...[
              SliverToBoxAdapter(
                child: SectionHeader(
                  title: category,
                  top: i == 0 ? m.s2 : null,
                ),
              ),
              SliverPanel(
                itemCount: byCategory[category]!.length,
                itemBuilder: (context, j) =>
                    rowBuilder(context, byCategory[category]![j]),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Adds a food to the bank, or edits one. Saves before closing, so a
/// failed save keeps what was typed; closes with the saved food.
class _FoodItemSheet extends ConsumerStatefulWidget {
  const _FoodItemSheet({this.existing, required this.initialType});

  final FoodListItem? existing;
  final FoodListType initialType;

  @override
  ConsumerState<_FoodItemSheet> createState() => _FoodItemSheetState();
}

class _FoodItemSheetState extends ConsumerState<_FoodItemSheet> {
  final _form = AppFormController();
  late final _item = TextEditingController(text: widget.existing?.item ?? '');
  late final _category = TextEditingController(
    text: widget.existing?.category ?? '',
  );
  late FoodListType _type = widget.initialType;

  @override
  void dispose() {
    _form.dispose();
    _item.dispose();
    _category.dispose();
    super.dispose();
  }

  Future<Object?> _save() async {
    final notifier = ref.read(foodListProvider.notifier);
    final value = FoodListItem(
      id: widget.existing?.id ?? const Uuid().v4(),
      listType: _type,
      category: _category.text.trim(),
      item: _item.text.trim(),
    );
    final ok = await runWithFeedback(
      context,
      () => widget.existing == null
          ? notifier.create(value)
          : notifier.updateItem(value),
    );
    return ok ? value : null;
  }

  /// The categories this list already uses, so a second food goes under
  /// "نشويات" instead of a near-duplicate spelling.
  String? _categoryHelper(List<FoodListItem> all) {
    final used = {
      for (final i in all)
        if (i.listType == _type && i.category.trim().isNotEmpty)
          i.category.trim(),
    }.toList()..sort();
    if (used.isEmpty) return null;
    return 'المستخدمة في ${_listName(_type)}: ${used.join('، ')}';
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    final all = ref.watch(foodListProvider).valueOrNull ?? const [];
    return EditorSheet(
      title: editing ? 'تعديل الصنف' : 'صنف جديد',
      submitLabel: editing ? 'حفظ الصنف' : 'إضافة الصنف',
      controller: _form,
      onSubmit: _save,
      children: [
        AppTextField(
          label: 'اسم الصنف',
          controller: _item,
          required: true,
          hint: 'مثال: خبز أسمر',
          textInputAction: TextInputAction.next,
        ),
        AppTextField(
          label: 'التصنيف',
          controller: _category,
          required: true,
          hint: 'مثال: نشويات',
          helper: _categoryHelper(all),
          textInputAction: TextInputAction.done,
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FieldLabel('القائمة', required: true),
            AppSegmented<FoodListType>(
              expand: true,
              segments: const [
                (FoodListType.allowed, 'مسموح'),
                (FoodListType.forbidden, 'ممنوع'),
              ],
              selected: _type,
              onChanged: (t) {
                if (t == _type) return;
                _form.markDirty();
                setState(() => _type = t);
              },
            ),
          ],
        ),
      ],
    );
  }
}
