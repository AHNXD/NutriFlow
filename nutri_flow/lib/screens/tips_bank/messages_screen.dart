import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../models/tip.dart';
import '../../providers/tips_providers.dart';
import '../../theme/tokens.dart';
import '../../ui/arabic_text.dart';
import '../../ui/buttons.dart';
import '../../ui/dialogs.dart';
import '../../ui/fields.dart';
import '../../ui/page.dart';
import '../../ui/panel.dart';
import '../../ui/states.dart';
import '../../ui/ui_strings.dart';
import 'excerpt.dart';

/// The motivational-messages bank: the one-line headings a plan's days are
/// given. Searchable by text.
/// Page pattern: List / Index; a message is one field, so it is edited in
/// place in its own row, and a new one starts as an editing row at the top.
class MessagesScreen extends ConsumerStatefulWidget {
  const MessagesScreen({super.key});

  @override
  ConsumerState<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends ConsumerState<MessagesScreen> {
  final _search = TextEditingController();

  /// The message whose row is a text field, if any.
  String? _editingId;

  /// A new message is being written in a row at the top.
  bool _adding = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _startNew() => setState(() {
    _adding = true;
    _editingId = null;
  });

  void _startEdit(MotivationalMessage m) => setState(() {
    _adding = false;
    _editingId = m.id;
  });

  void _stopEditing() => setState(() {
    _adding = false;
    _editingId = null;
  });

  /// Writes the row's text; true closes the row. An unchanged message
  /// closes without a write.
  Future<bool> _save(MotivationalMessage? existing, String text) async {
    if (existing != null && existing.text == text) {
      _stopEditing();
      return true;
    }
    final notifier = ref.read(motivationalMessageListProvider.notifier);
    final ok = await runWithFeedback(
      context,
      () => existing == null
          ? notifier.create(
              MotivationalMessage(id: const Uuid().v4(), text: text),
            )
          : notifier.updateMessage(
              MotivationalMessage(id: existing.id, text: text),
            ),
      success: existing == null ? 'أُضيفت الرسالة.' : 'حُفظت الرسالة.',
    );
    if (ok && mounted) _stopEditing();
    return ok;
  }

  Future<void> _delete(MotivationalMessage m) async {
    final confirmed = await confirmDestructive(
      context,
      title: 'حذف رسالة «${excerpt(m.text)}»؟',
      body:
          'تبقى عنوانًا للأيام التي اختيرت لها في الخطط. لا يمكن التراجع عن هذا الإجراء.',
      confirmLabel: 'حذف الرسالة',
    );
    if (!confirmed || !mounted) return;
    if (_editingId == m.id) _stopEditing();
    await runWithFeedback(
      context,
      () => ref.read(motivationalMessageListProvider.notifier).delete(m.id),
      success: 'حُذفت الرسالة.',
      failure: UiStrings.deleteFailed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(motivationalMessageListProvider);
    final m = context.metrics;
    // A new message is a row without a message (null) above the others.
    final rows = messages.whenData<List<MotivationalMessage?>>(
      (list) => [if (_adding) null, ...list],
    );
    return AppPage(
      onRefresh: () =>
          ref.read(motivationalMessageListProvider.notifier).refresh(),
      header: PageHeader(
        title: 'الرسائل التحفيزية',
        subtitle: 'عنوان كل يوم في الخطة',
        actions: [
          AppButton(
            label: 'رسالة جديدة',
            icon: Icons.add,
            onPressed: _startNew,
          ),
        ],
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsetsDirectional.only(bottom: m.s4),
            child: SearchField(
              controller: _search,
              semanticLabel: 'بحث في الرسائل التحفيزية بالنص',
              hint: 'ابحث في نص الرسالة',
              onChanged: (_) => setState(() {}),
            ),
          ),
        ),
        AsyncSliverPanel<MotivationalMessage?>(
          value: rows,
          query: _search.text,
          // The row being written stays visible whatever the search says.
          filter: (all) => [
            for (final x in all)
              if (x == null ||
                  x.id == _editingId ||
                  ArabicText.matches(x.text, _search.text))
                x,
          ],
          onClearQuery: () => setState(_search.clear),
          onRetry: () =>
              ref.read(motivationalMessageListProvider.notifier).refresh(),
          skeletonLeading: false,
          empty: StateMessage(
            icon: Icons.format_quote_outlined,
            title: 'لا رسائل تحفيزية بعد',
            body:
                'تُكتب الرسالة هنا مرة واحدة، ثم تُختار عنوانًا لأي يوم في الخطط.',
            action: AppButton.secondary(
              label: 'إضافة أول رسالة',
              icon: Icons.add,
              onPressed: _startNew,
            ),
          ),
          itemBuilder: (context, x) {
            if (x == null) {
              return _MessageEditorRow(
                key: const ValueKey('new-message'),
                initialText: '',
                onSave: (text) => _save(null, text),
                onCancel: _stopEditing,
              );
            }
            if (x.id == _editingId) {
              return _MessageEditorRow(
                key: ValueKey('edit-${x.id}'),
                initialText: x.text,
                onSave: (text) => _save(x, text),
                onCancel: _stopEditing,
              );
            }
            return AppListRow(
              key: ValueKey(x.id),
              title: x.text,
              showChevron: false,
              onTap: () => _startEdit(x),
              menu: RowMenu(
                tooltip: 'خيارات رسالة ${excerpt(x.text)}',
                items: [
                  RowMenuItem(
                    label: 'تعديل الرسالة',
                    icon: Icons.edit_outlined,
                    onSelected: () => _startEdit(x),
                  ),
                  RowMenuItem(
                    label: 'حذف الرسالة',
                    icon: Icons.delete_outline,
                    destructive: true,
                    onSelected: () => _delete(x),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// A message row turned into its own editor: the text where the title was,
/// save and cancel where the ⋯ was, at the row's height so nothing below
/// moves. Enter saves, Escape cancels. An empty message is not saved: the
/// field turns red and says what is missing, without growing.
class _MessageEditorRow extends StatefulWidget {
  const _MessageEditorRow({
    super.key,
    required this.initialText,
    required this.onSave,
    required this.onCancel,
  });

  final String initialText;

  /// Writes the text; true when it was saved (the row then closes).
  final Future<bool> Function(String text) onSave;
  final VoidCallback onCancel;

  @override
  State<_MessageEditorRow> createState() => _MessageEditorRowState();
}

class _MessageEditorRowState extends State<_MessageEditorRow> {
  late final _text = TextEditingController(text: widget.initialText);
  final _focus = FocusNode();
  bool _invalid = false;
  bool _busy = false;

  static const _missing = 'اكتب نص الرسالة قبل الحفظ.';

  @override
  void initState() {
    super.initState();
    // Opened by a tap on the row or on "رسالة جديدة": typing starts at once.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final text = _text.text.trim();
    if (text.isEmpty) {
      setState(() => _invalid = true);
      _focus.requestFocus();
      SemanticsService.sendAnnouncement(
        View.of(context),
        _missing,
        Directionality.of(context),
      );
      return;
    }
    setState(() => _busy = true);
    final ok = await widget.onSave(text);
    if (!ok && mounted) {
      setState(() => _busy = false);
      _focus.requestFocus();
    }
  }

  void _cancel() {
    if (!_busy) widget.onCancel();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final borders = Theme.of(context).inputDecorationTheme;
    // The field's padding plus the row's puts the text exactly where the
    // row's title was.
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): _submit,
        const SingleActivator(LogicalKeyboardKey.numpadEnter): _submit,
        const SingleActivator(LogicalKeyboardKey.escape): _cancel,
      },
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: m.rowMinHeight),
        child: Padding(
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: m.s1,
            vertical: m.s2,
          ),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  label: 'نص الرسالة',
                  child: TextField(
                    controller: _text,
                    focusNode: _focus,
                    enabled: !_busy,
                    // One line, scrolling sideways: the row keeps its
                    // height while the text is longer than the field.
                    maxLines: 1,
                    keyboardType: TextInputType.text,
                    textInputAction: TextInputAction.done,
                    style: context.text.titleMedium,
                    onChanged: (_) {
                      if (_invalid) setState(() => _invalid = false);
                    },
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      hintText: _invalid
                          ? _missing
                          : 'مثال: خطوة صغيرة كل يوم تكفي.',
                      // The hint in the value's style, so an empty field is
                      // as tall as a filled one.
                      hintStyle: context.text.titleMedium?.copyWith(
                        color: _invalid ? p.danger : p.inkMuted,
                      ),
                      enabledBorder: _invalid ? borders.errorBorder : null,
                      focusedBorder: _invalid
                          ? borders.focusedErrorBorder
                          : null,
                    ),
                  ),
                ),
              ),
              SizedBox(width: m.s1),
              AppIconButton(
                icon: Icons.check,
                tooltip: 'حفظ الرسالة',
                shortcut: 'Enter',
                color: p.accent,
                onPressed: _busy ? null : _submit,
              ),
              AppIconButton(
                icon: Icons.close,
                tooltip: UiStrings.cancel,
                shortcut: 'Esc',
                onPressed: _busy ? null : _cancel,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
