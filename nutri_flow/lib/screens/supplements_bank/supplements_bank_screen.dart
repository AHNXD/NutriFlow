import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../models/supplement.dart';
import '../../providers/drink_supplement_providers.dart';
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

/// The supplements bank: supplements a plan can prescribe, each with the
/// dose and timing a plan starts from. Searchable by name.
/// Page pattern: List / Index; the editor is a sheet (four short fields).
class SupplementsBankScreen extends ConsumerStatefulWidget {
  const SupplementsBankScreen({super.key});

  @override
  ConsumerState<SupplementsBankScreen> createState() =>
      _SupplementsBankScreenState();
}

class _SupplementsBankScreenState extends ConsumerState<SupplementsBankScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _open({Supplement? existing}) async {
    final saved = await showEditorSheet<Supplement>(
      context,
      builder: (_) => _SupplementSheet(existing: existing),
    );
    if (saved == null || !mounted) return;
    showFeedback(
      context,
      existing == null ? 'أُضيف ${saved.name}.' : 'حُفظ ${saved.name}.',
    );
  }

  Future<void> _delete(Supplement s) async {
    final confirmed = await confirmDestructive(
      context,
      title: 'حذف مكمّل «${s.name}»؟',
      body:
          'تبقى جرعته في الخطط التي يظهر فيها لكن بلا اسم. لا يمكن التراجع عن هذا الإجراء.',
      confirmLabel: 'حذف المكمّل',
    );
    if (!confirmed || !mounted) return;
    await runWithFeedback(
      context,
      () => ref.read(supplementListProvider.notifier).delete(s.id),
      success: 'حُذف مكمّل ${s.name}.',
      failure: UiStrings.deleteFailed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final supplements = ref.watch(supplementListProvider);
    final m = context.metrics;
    return AppPage(
      onRefresh: () => ref.read(supplementListProvider.notifier).refresh(),
      header: PageHeader(
        title: 'المكملات الغذائية',
        subtitle: 'الجرعات والتوقيت الافتراضي',
        actions: [
          AppButton(label: 'مكمّل جديد', icon: Icons.add, onPressed: _open),
        ],
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsetsDirectional.only(bottom: m.s4),
            child: SearchField(
              controller: _search,
              semanticLabel: 'بحث في المكملات بالاسم',
              hint: 'ابحث باسم المكمّل',
              onChanged: (_) => setState(() {}),
            ),
          ),
        ),
        AsyncSliverPanel<Supplement>(
          value: supplements,
          query: _search.text,
          filter: (all) => [
            for (final s in all)
              if (ArabicText.matches(s.name, _search.text)) s,
          ],
          onClearQuery: () => setState(_search.clear),
          onRetry: () => ref.read(supplementListProvider.notifier).refresh(),
          skeletonLeading: false,
          empty: StateMessage(
            icon: Icons.medication_outlined,
            title: 'لا مكملات غذائية بعد',
            body:
                'يُحفظ كل مكمّل هنا مرة واحدة بجرعته وتوقيته المعتادين، ثم يُضاف إلى الخطط ويُعدَّل لكل حالة.',
            action: AppButton.secondary(
              label: 'إضافة أول مكمّل',
              icon: Icons.add,
              onPressed: _open,
            ),
          ),
          itemBuilder: (context, s) => AppListRow(
            key: ValueKey(s.id),
            title: s.name,
            subtitle: _meta(s),
            showChevron: false,
            onTap: () => _open(existing: s),
            menu: RowMenu(
              tooltip: 'خيارات مكمّل ${s.name}',
              items: [
                RowMenuItem(
                  label: 'تعديل المكمّل',
                  icon: Icons.edit_outlined,
                  onSelected: () => _open(existing: s),
                ),
                RowMenuItem(
                  label: 'حذف المكمّل',
                  icon: Icons.delete_outline,
                  destructive: true,
                  onSelected: () => _delete(s),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// The defaults a plan starts from: "1000 وحدة · بعد الفطور".
  String? _meta(Supplement s) {
    final parts = [
      for (final v in [s.defaultDose, s.defaultTiming])
        if (v != null && v.trim().isNotEmpty) v.trim(),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }
}

/// Adds a supplement to the bank, or edits one. Saves before closing, so a
/// failed save keeps what was typed; closes with the saved supplement.
class _SupplementSheet extends ConsumerStatefulWidget {
  const _SupplementSheet({this.existing});

  final Supplement? existing;

  @override
  ConsumerState<_SupplementSheet> createState() => _SupplementSheetState();
}

class _SupplementSheetState extends ConsumerState<_SupplementSheet> {
  final _form = AppFormController();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _dose = TextEditingController(
    text: widget.existing?.defaultDose ?? '',
  );
  late final _timing = TextEditingController(
    text: widget.existing?.defaultTiming ?? '',
  );
  late final _notes = TextEditingController(
    text: widget.existing?.defaultNotes ?? '',
  );

  @override
  void dispose() {
    _form.dispose();
    _name.dispose();
    _dose.dispose();
    _timing.dispose();
    _notes.dispose();
    super.dispose();
  }

  String? _clean(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<Object?> _save() async {
    final notifier = ref.read(supplementListProvider.notifier);
    final value = Supplement(
      id: widget.existing?.id ?? const Uuid().v4(),
      name: _name.text.trim(),
      defaultDose: _clean(_dose),
      defaultTiming: _clean(_timing),
      defaultNotes: _clean(_notes),
    );
    final ok = await runWithFeedback(
      context,
      () => widget.existing == null
          ? notifier.create(value)
          : notifier.updateSupplement(value),
    );
    return ok ? value : null;
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return EditorSheet(
      title: editing ? 'تعديل المكمّل' : 'مكمّل جديد',
      submitLabel: editing ? 'حفظ المكمّل' : 'إضافة المكمّل',
      controller: _form,
      onSubmit: _save,
      children: [
        AppTextField(
          label: 'اسم المكمّل',
          controller: _name,
          required: true,
          hint: 'مثال: فيتامين د',
          textInputAction: TextInputAction.next,
        ),
        AppTextField(
          label: 'الجرعة الافتراضية',
          controller: _dose,
          hint: 'مثال: 1000 وحدة',
          textInputAction: TextInputAction.next,
        ),
        AppTextField(
          label: 'التوقيت الافتراضي',
          controller: _timing,
          hint: 'مثال: بعد الفطور',
          textInputAction: TextInputAction.next,
        ),
        AppTextField(
          label: 'ملاحظات',
          controller: _notes,
          helper: 'تُنسخ مع الجرعة والتوقيت عند إضافته إلى خطة.',
          minLines: 2,
          maxLines: 3,
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
        ),
      ],
    );
  }
}
