import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../models/exchange_food.dart';
import '../../models/exchange_math.dart';
import '../../providers/exchange_food_providers.dart';
import '../../theme/tokens.dart';
import '../../ui/dialogs.dart';
import '../../ui/fields.dart';
import '../../ui/form_surfaces.dart';
import '../../ui/number_input.dart';
import '../../ui/page.dart';

/// Adds a food to the exchange bank, or edits one. Pass [existing] to edit.
///
/// A page rather than a sheet: a name, a measure and six group counts take
/// a while to enter. The food is saved before the page closes, so a failed
/// save keeps everything that was typed. Page pattern: Form (page).
class ExchangeFoodFormScreen extends ConsumerStatefulWidget {
  const ExchangeFoodFormScreen({super.key, this.existing});

  final ExchangeFood? existing;

  @override
  ConsumerState<ExchangeFoodFormScreen> createState() =>
      _ExchangeFoodFormScreenState();
}

class _ExchangeFoodFormScreenState
    extends ConsumerState<ExchangeFoodFormScreen> {
  final _form = AppFormController();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _measure = TextEditingController(
    text: widget.existing?.householdMeasure ?? '',
  );
  late final _grams = TextEditingController(
    text: widget.existing?.grams == null ? '' : _trim(widget.existing!.grams!),
  );
  late final _notes = TextEditingController(text: widget.existing?.notes ?? '');

  /// One field per group rather than an add/remove list: there are only
  /// six groups, and a fixed grid makes a multi-group food (pizza) as easy
  /// to enter as a single-group one (an egg).
  late final Map<ExchangeGroup, TextEditingController> _counts = () {
    final existing = <ExchangeGroup, double>{
      for (final a in widget.existing?.allocations ?? const [])
        a.group: a.count,
    };
    return {
      for (final g in ExchangeGroup.values)
        g: TextEditingController(
          text: existing[g] == null ? '' : _trim(existing[g]!),
        ),
    };
  }();

  /// Saved values exactly as stored, without trailing ".0".
  static String _trim(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toString();

  @override
  void dispose() {
    _form.dispose();
    for (final c in [_name, _measure, _grams, _notes, ..._counts.values]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _text(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<Object?> _save() async {
    final notifier = ref.read(exchangeFoodListProvider.notifier);
    final grams = NumberInput.parse(_grams.text);
    final food = ExchangeFood(
      id: widget.existing?.id ?? const Uuid().v4(),
      name: _name.text.trim(),
      householdMeasure: _text(_measure),
      grams: (grams != null && grams > 0) ? grams : null,
      allocations: _allocationsOf(_counts),
      notes: _text(_notes),
      createdAt: widget.existing?.createdAt,
    );
    final ok = await runWithFeedback(
      context,
      () => widget.existing != null
          ? notifier.updateFood(food)
          : notifier.create(food),
    );
    return ok ? food : null;
  }

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final editing = widget.existing != null;
    return FormPage(
      title: editing ? 'تعديل الصنف' : 'صنف جديد',
      subtitle: editing ? widget.existing!.name : null,
      submitLabel: editing ? 'حفظ الصنف' : 'إضافة الصنف',
      controller: _form,
      onSubmit: _save,
      children: [
        AppTextField(
          label: 'اسم الصنف',
          controller: _name,
          required: true,
          hint: 'مثال: خبز عربي',
          textInputAction: TextInputAction.next,
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: AppTextField(
                label: 'المقياس المنزلي',
                controller: _measure,
                hint: 'مثال: ٢ حبة',
                textInputAction: TextInputAction.next,
              ),
            ),
            SizedBox(width: m.s3),
            Expanded(
              flex: 2,
              child: NumberField(
                label: 'الوزن',
                controller: _grams,
                unit: 'غ',
                min: 0,
                decimals: 2,
              ),
            ),
          ],
        ),
        _GroupCounts(counts: _counts),
        AppTextField(
          label: 'ملاحظات',
          controller: _notes,
          minLines: 2,
          maxLines: 4,
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
        ),
      ],
    );
  }
}

/// The counts above zero, in group order. Empty fields are groups the food
/// does not belong to.
List<ExchangeAllocation> _allocationsOf(
  Map<ExchangeGroup, TextEditingController> counts,
) => [
  for (final MapEntry(key: group, value: c) in counts.entries)
    if ((NumberInput.parse(c.text) ?? 0) > 0)
      ExchangeAllocation(group: group, count: NumberInput.parse(c.text)!),
];

/// The six group counts, the macros they add up to, and the form's one
/// cross-field rule: a food has to be worth at least one exchange.
///
/// Registers with the form like a field, so Save reveals the rule and moves
/// focus here alongside every other field that needs attention.
class _GroupCounts extends StatefulWidget {
  const _GroupCounts({required this.counts});

  final Map<ExchangeGroup, TextEditingController> counts;

  @override
  State<_GroupCounts> createState() => _GroupCountsState();
}

class _GroupCountsState extends State<_GroupCounts> implements AppFieldHandle {
  final _firstFocus = FocusNode();
  AppFormController? _form;
  bool _showError = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final form = AppFormScope.maybeOf(context);
    if (form != _form) {
      _form?.unregister(this);
      _form = form?..register(this);
    }
  }

  @override
  void dispose() {
    _form?.unregister(this);
    _firstFocus.dispose();
    super.dispose();
  }

  bool get _hasAny => _allocationsOf(widget.counts).isNotEmpty;

  @override
  bool validateNow() {
    final valid = _hasAny;
    if (mounted && _showError == valid) setState(() => _showError = !valid);
    return valid;
  }

  @override
  void focusAndReveal() {
    _firstFocus.requestFocus();
    Scrollable.ensureVisible(
      context,
      alignment: 0.1,
      duration: resolveMotion(context, context.motion.medium),
    );
  }

  @override
  double? get top {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached) return null;
    return box.localToGlobal(Offset.zero).dy;
  }

  void _onChanged() => setState(() {
    if (_showError && _hasAny) _showError = false;
  });

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final groups = ExchangeGroup.values;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'كم حصة يساوي هذا الصنف؟', top: 0),
        Padding(
          padding: EdgeInsetsDirectional.only(bottom: m.s4),
          child: Text(
            'اترك المجموعات غير المعنية فارغة. قد يقع الصنف في أكثر من مجموعة.',
            style: context.text.bodyMedium?.copyWith(
              color: context.palette.inkMuted,
            ),
          ),
        ),
        LayoutBuilder(
          // Two across where each group's per-exchange line fits on one
          // line; one per line on a phone.
          builder: (context, constraints) {
            final perRow = constraints.maxWidth < m.formMaxWidth * 0.75 ? 1 : 2;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: m.s4,
              children: [
                for (var i = 0; i < groups.length; i += perRow)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (j, group)
                          in groups.skip(i).take(perRow).indexed) ...[
                        if (j > 0) SizedBox(width: m.s3),
                        Expanded(
                          child: _CountField(
                            group: group,
                            controller: widget.counts[group]!,
                            focusNode: i == 0 && j == 0 ? _firstFocus : null,
                            onChanged: _onChanged,
                          ),
                        ),
                      ],
                    ],
                  ),
              ],
            );
          },
        ),
        SizedBox(height: m.s4),
        _Worth(
          allocations: _allocationsOf(widget.counts),
          showError: _showError,
        ),
      ],
    );
  }
}

/// One group's count, with what a single exchange of it carries.
class _CountField extends StatelessWidget {
  const _CountField({
    required this.group,
    required this.controller,
    required this.onChanged,
    this.focusNode,
  });

  final ExchangeGroup group;
  final TextEditingController controller;
  final VoidCallback onChanged;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final v = ExchangeSolver.valueOf(group);
    return NumberField(
      label: group.labelAr,
      controller: controller,
      focusNode: focusNode,
      unit: 'حصة',
      min: 0,
      decimals: 2,
      showOptional: false,
      helper:
          'الحصة: كارب ${v.carbGrams.round()} · بروتين '
          '${v.proteinGrams.round()} · دهون ${v.fatGrams.round()} غ',
      onChanged: (_) => onChanged(),
    );
  }
}

/// What the counts add up to, or — before any is entered — the rule that
/// at least one is needed, shown as an error once Save has been tried.
class _Worth extends StatelessWidget {
  const _Worth({required this.allocations, required this.showError});

  final List<ExchangeAllocation> allocations;
  final bool showError;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final empty = allocations.isEmpty;
    final macros = ExchangeFood(
      id: '',
      name: '',
      allocations: allocations,
    ).macros();
    final (fill, ink) = showError
        ? (p.dangerWeak, p.danger)
        : empty
        ? (p.sunken, p.inkMuted)
        : (p.accentWeak, p.ink);
    return Semantics(
      liveRegion: showError,
      child: DecoratedBox(
        decoration: BoxDecoration(color: fill, borderRadius: m.controlRadius),
        child: Padding(
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: m.s3,
            vertical: m.s2,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsetsDirectional.only(top: m.s1 / 2),
                child: Icon(
                  showError ? Icons.error_outline : Icons.calculate_outlined,
                  size: m.iconMedium,
                  color: showError ? p.danger : p.inkMuted,
                ),
              ),
              SizedBox(width: m.s2),
              Expanded(
                child: Text(
                  empty
                      ? 'أدخل حصة واحدة على الأقل.'
                      : 'كارب ${macros.carb.round()} غ · بروتين '
                            '${macros.protein.round()} غ · دهون '
                            '${macros.fat.round()} غ ≈ ${macros.kcal.round()} سعرة',
                  style: context.text.bodyMedium?.copyWith(color: ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
