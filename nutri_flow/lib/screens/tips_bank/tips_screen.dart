import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../models/tip.dart';
import '../../providers/tips_providers.dart';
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
import 'excerpt.dart';

/// The tips bank: the lines a plan can close with, each under a category.
/// Searchable by text or category.
/// Page pattern: List / Index; the editor is a sheet (two short fields).
class TipsScreen extends ConsumerStatefulWidget {
  const TipsScreen({super.key});

  @override
  ConsumerState<TipsScreen> createState() => _TipsScreenState();
}

class _TipsScreenState extends ConsumerState<TipsScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _open({Tip? existing}) async {
    final saved = await showEditorSheet<Tip>(
      context,
      builder: (_) => _TipSheet(existing: existing),
    );
    if (saved == null || !mounted) return;
    showFeedback(
      context,
      existing == null ? 'أُضيفت النصيحة.' : 'حُفظت النصيحة.',
    );
  }

  Future<void> _delete(Tip tip) async {
    final confirmed = await confirmDestructive(
      context,
      title: 'حذف نصيحة «${excerpt(tip.text)}»؟',
      body:
          'تبقى في الخطط التي اختيرت فيها ختامًا. لا يمكن التراجع عن هذا الإجراء.',
      confirmLabel: 'حذف النصيحة',
    );
    if (!confirmed || !mounted) return;
    await runWithFeedback(
      context,
      () => ref.read(tipListProvider.notifier).delete(tip.id),
      success: 'حُذفت النصيحة.',
      failure: UiStrings.deleteFailed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tips = ref.watch(tipListProvider);
    final m = context.metrics;
    return AppPage(
      onRefresh: () => ref.read(tipListProvider.notifier).refresh(),
      header: PageHeader(
        title: 'النصائح',
        subtitle: 'رسالة الختام في آخر الخطة',
        actions: [
          AppButton(label: 'نصيحة جديدة', icon: Icons.add, onPressed: _open),
        ],
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsetsDirectional.only(bottom: m.s4),
            child: SearchField(
              controller: _search,
              semanticLabel: 'بحث في النصائح بالنص أو التصنيف',
              hint: 'ابحث في نص النصيحة أو تصنيفها',
              onChanged: (_) => setState(() {}),
            ),
          ),
        ),
        AsyncSliverPanel<Tip>(
          value: tips,
          query: _search.text,
          filter: (all) => [
            for (final t in all)
              if (ArabicText.matches(t.text, _search.text) ||
                  ArabicText.matches(t.category.labelAr, _search.text))
                t,
          ],
          onClearQuery: () => setState(_search.clear),
          onRetry: () => ref.read(tipListProvider.notifier).refresh(),
          skeletonLeading: false,
          empty: StateMessage(
            icon: Icons.lightbulb_outline,
            title: 'لا نصائح بعد',
            body:
                'تُكتب النصيحة هنا مرة واحدة، ثم تُختار ختامًا لأي خطة بدل كتابتها من جديد.',
            action: AppButton.secondary(
              label: 'إضافة أول نصيحة',
              icon: Icons.add,
              onPressed: _open,
            ),
          ),
          itemBuilder: (context, t) => AppListRow(
            key: ValueKey(t.id),
            title: t.text,
            subtitle: t.category.labelAr,
            showChevron: false,
            onTap: () => _open(existing: t),
            menu: RowMenu(
              tooltip: 'خيارات نصيحة ${excerpt(t.text)}',
              items: [
                RowMenuItem(
                  label: 'تعديل النصيحة',
                  icon: Icons.edit_outlined,
                  onSelected: () => _open(existing: t),
                ),
                RowMenuItem(
                  label: 'حذف النصيحة',
                  icon: Icons.delete_outline,
                  destructive: true,
                  onSelected: () => _delete(t),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Adds a tip to the bank, or edits one. Saves before closing, so a failed
/// save keeps what was typed; closes with the saved tip.
class _TipSheet extends ConsumerStatefulWidget {
  const _TipSheet({this.existing});

  final Tip? existing;

  @override
  ConsumerState<_TipSheet> createState() => _TipSheetState();
}

class _TipSheetState extends ConsumerState<_TipSheet> {
  final _form = AppFormController();
  late final _text = TextEditingController(text: widget.existing?.text ?? '');
  late TipCategory _category = widget.existing?.category ?? TipCategory.general;

  @override
  void dispose() {
    _form.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<Object?> _save() async {
    final notifier = ref.read(tipListProvider.notifier);
    final value = Tip(
      id: widget.existing?.id ?? const Uuid().v4(),
      text: _text.text.trim(),
      category: _category,
    );
    final ok = await runWithFeedback(
      context,
      () => widget.existing == null
          ? notifier.create(value)
          : notifier.updateTip(value),
    );
    return ok ? value : null;
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return EditorSheet(
      title: editing ? 'تعديل النصيحة' : 'نصيحة جديدة',
      submitLabel: editing ? 'حفظ النصيحة' : 'إضافة النصيحة',
      controller: _form,
      onSubmit: _save,
      children: [
        AppTextField(
          label: 'نص النصيحة',
          controller: _text,
          required: true,
          hint: 'مثال: النوم الكافي يساعد على ضبط الشهية.',
          minLines: 3,
          maxLines: 6,
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FieldLabel('التصنيف', required: true),
            AppSegmented<TipCategory>(
              expand: true,
              segments: [for (final c in TipCategory.values) (c, c.labelAr)],
              selected: _category,
              onChanged: (c) {
                if (c == _category) return;
                _form.markDirty();
                setState(() => _category = c);
              },
            ),
          ],
        ),
      ],
    );
  }
}
