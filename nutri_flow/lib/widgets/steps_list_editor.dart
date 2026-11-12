import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../ui/buttons.dart';
import '../ui/fields.dart';

/// Numbered free-text steps, shared by the recipe, drink and meal forms.
/// Edits mark the surrounding form as changed.
class StepsListEditor extends StatefulWidget {
  const StepsListEditor({
    super.key,
    required this.initial,
    required this.onChanged,
    this.label = 'طريقة التحضير',
    this.optional = true,
  });

  final List<String> initial;
  final ValueChanged<List<String>> onChanged;
  final String label;
  final bool optional;

  @override
  State<StepsListEditor> createState() => _StepsListEditorState();
}

class _StepsListEditorState extends State<StepsListEditor> {
  late final List<TextEditingController> _controllers = widget.initial.isEmpty
      ? [TextEditingController()]
      : [for (final s in widget.initial) TextEditingController(text: s)];

  void _emit() {
    AppFormScope.maybeOf(context)?.markDirty();
    widget.onChanged([
      for (final c in _controllers)
        if (c.text.trim().isNotEmpty) c.text.trim(),
    ]);
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _remove(int i) => setState(() {
    _controllers.removeAt(i).dispose();
    if (_controllers.isEmpty) _controllers.add(TextEditingController());
    _emit();
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: m.s3,
      children: [
        Row(
          children: [
            Expanded(
              child: FieldLabel(widget.label, optional: widget.optional),
            ),
            AppButton.ghost(
              label: 'إضافة خطوة',
              icon: Icons.add,
              onPressed: () =>
                  setState(() => _controllers.add(TextEditingController())),
            ),
          ],
        ),
        for (var i = 0; i < _controllers.length; i++)
          Row(
            key: ObjectKey(_controllers[i]),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: SizedBox(
                  height: m.controlHeight,
                  child: Center(
                    child: SizedBox.square(
                      dimension: m.iconMedium + m.s1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: p.sunken,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '${i + 1}',
                            style: context.text.labelSmall,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(width: m.s2),
              Expanded(
                child: Semantics(
                  label: 'الخطوة ${i + 1}',
                  child: TextField(
                    controller: _controllers[i],
                    minLines: 1,
                    maxLines: 4,
                    keyboardType: TextInputType.multiline,
                    style: context.text.bodyLarge,
                    decoration: const InputDecoration(
                      hintText: 'مثل: يُسلق البيض 8 دقائق',
                    ),
                    onChanged: (_) => _emit(),
                  ),
                ),
              ),
              AppIconButton(
                icon: Icons.close,
                tooltip: 'حذف الخطوة ${i + 1}',
                onPressed:
                    _controllers.length == 1 && _controllers.first.text.isEmpty
                    ? null
                    : () => _remove(i),
              ),
            ],
          ),
      ],
    );
  }
}
