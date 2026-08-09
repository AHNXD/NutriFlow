import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/tip.dart';
import '../providers/tips_providers.dart';
import '../theme/app_theme.dart';

/// Sets the message printed on the last page of the exported PDF.
///
/// The dietitian picks one of their saved tips (بنك النصائح) or writes a
/// one-off message; the chosen *text* is stored on the plan rather than a
/// reference to the tip, so editing that tip later cannot silently rewrite
/// a plan that has already been sent out.
class ClosingMessagePicker extends ConsumerWidget {
  const ClosingMessagePicker({
    super.key,
    required this.current,
    required this.onChanged,
  });

  /// Null means the PDF's built-in default is in use.
  final String? current;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDefault = current == null || current!.trim().isEmpty;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.auto_awesome_outlined,
                  size: 18,
                  color: AppColors.violet,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'الرسالة الختامية',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'تظهر في آخر صفحة من ملف الـPDF',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(AppRadius.control),
              ),
              child: Text(
                isDefault ? 'كل خطوة تقرّبك من هدفك' : current!,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontStyle: isDefault ? FontStyle.italic : FontStyle.normal,
                  color: isDefault ? AppColors.inkMuted : AppColors.ink,
                ),
              ),
            ),
            if (isDefault)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'الرسالة الافتراضية',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => _edit(context, ref),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('تغيير'),
                ),
                if (!isDefault)
                  TextButton(
                    onPressed: () => onChanged(null),
                    child: const Text('استعادة الافتراضية'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final tips = ref.read(tipListProvider).valueOrNull ?? const <Tip>[];
    final result = await showDialog<String?>(
      context: context,
      builder: (_) => _ClosingMessageDialog(initial: current ?? '', tips: tips),
    );
    // Null result = dialog dismissed; the sentinel below means "cleared".
    if (result == null) return;
    onChanged(result.isEmpty ? null : result);
  }
}

class _ClosingMessageDialog extends StatefulWidget {
  const _ClosingMessageDialog({required this.initial, required this.tips});

  final String initial;
  final List<Tip> tips;

  @override
  State<_ClosingMessageDialog> createState() => _ClosingMessageDialogState();
}

class _ClosingMessageDialogState extends State<_ClosingMessageDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('الرسالة الختامية'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              minLines: 2,
              maxLines: 4,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'رسالة تظهر في آخر صفحة...',
              ),
            ),
            if (widget.tips.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'بنك النصائح فارغ — يمكن إضافة نصائح من الشاشة الرئيسية '
                  'لاختيارها هنا لاحقًا.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              )
            else ...[
              const Padding(
                padding: EdgeInsets.only(top: 14, bottom: 4),
                child: Text('أو من بنك النصائح:'),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final tip in widget.tips)
                      ListTile(
                        dense: true,
                        title: Text(tip.text),
                        subtitle: Text(tip.category.labelAr),
                        selected: tip.text == _controller.text,
                        onTap: () =>
                            setState(() => _controller.text = tip.text),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          // An empty string is the "use the default again" signal.
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}
