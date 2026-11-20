import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/plan_builder/food_picker_sheet.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/food/exchange_groups.dart';
import 'package:nutri_flow/widgets/food/food_sheets.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';

/// The longest note the database keeps (migration 20261120110000).
const _maxNote = 200;

/// Adds a portion to one meal of a day: so many exchanges of a food group
/// ("2 starch"), with an optional note; or, through "choose a specific
/// food", a bank food, in the food picker limited to the chosen group.
///
/// With [existing], edits that portion in place: its count and note, and
/// for a group portion its group.
Future<void> showPortionSheet(
  BuildContext context, {
  required String planId,
  required String planDayId,
  required MealType slot,
  required int sortOrder,
  String? dayMealId,
  String? label,
  MealFoodItem? existing,
}) async {
  final name = label ?? slot.label(AppLocalizations.of(context));
  final next = await showInkSheet<_SpecificFood>(
    context,
    builder: (_) => _PortionSheet(
      planId: planId,
      planDayId: planDayId,
      slot: slot,
      sortOrder: sortOrder,
      dayMealId: dayMealId,
      label: name,
      existing: existing,
    ),
  );
  // Null: saved, or closed. Otherwise a specific food is wanted instead.
  if (next == null || !context.mounted) return;
  await showFoodPicker(
    context,
    planId: planId,
    planDayId: planDayId,
    slot: slot,
    sortOrder: sortOrder,
    dayMealId: dayMealId,
    label: name,
    group: next.group,
  );
}

/// The sheet's answer when the dietitian would rather pick a bank food.
class _SpecificFood {
  const _SpecificFood(this.group);
  final ExchangeGroup? group;
}

class _PortionSheet extends ConsumerStatefulWidget {
  const _PortionSheet({
    required this.planId,
    required this.planDayId,
    required this.slot,
    required this.sortOrder,
    required this.label,
    this.dayMealId,
    this.existing,
  });

  final String planId;
  final String planDayId;
  final MealType slot;
  final int sortOrder;
  final String? dayMealId;
  final String label;
  final MealFoodItem? existing;

  @override
  ConsumerState<_PortionSheet> createState() => _PortionSheetState();
}

class _PortionSheetState extends ConsumerState<_PortionSheet> {
  final _form = GlobalKey<FormState>();
  late final _note = TextEditingController(text: widget.existing?.note ?? '');
  late ExchangeGroup? _group = widget.existing?.exchangeGroup;
  late double? _count = widget.existing?.portions ?? 1;
  bool _busy = false;

  /// A bank food already in the meal (even one that also names a group):
  /// only its count and note change.
  bool get _isFood => widget.existing != null && !widget.existing!.isBareGroup;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  /// The count as entered, when it is one the plan can hold.
  double? get _validCount {
    final n = _count;
    return n != null && n >= 0.5 && n <= maxItemPortions ? n : null;
  }

  String? get _noteText {
    final text = _note.text.trim();
    return text.isEmpty ? null : text;
  }

  /// The item as it would be saved now, or null while it lacks a group
  /// or a count.
  MealFoodItem? _item() {
    final count = _validCount;
    if (count == null) return null;
    final existing = widget.existing;
    if (_isFood) return existing!.withPortions(count, note: () => _noteText);
    final group = _group;
    if (group == null) return null;
    return MealFoodItem.fromGroup(
      group,
      id: existing?.id ?? '',
      planDayId: existing?.planDayId ?? widget.planDayId,
      mealType: existing?.mealType ?? widget.slot,
      portions: count,
      sortOrder: existing?.sortOrder ?? widget.sortOrder,
      dayMealId: existing == null ? widget.dayMealId : existing.dayMealId,
      note: _noteText,
    );
  }

  Future<void> _save() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    final item = _item();
    if (item == null) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(planDetailProvider(widget.planId).notifier);
    final adding = widget.existing == null;
    final ok = await runInk(
      context,
      () => adding ? notifier.addFood(item) : notifier.updateFood(item),
      success: adding
          ? l10n.planBuilderFoodAdded(
              ExchangeAllocation(
                group: item.exchangeGroup!,
                count: item.portions,
              ).label(l10n),
              widget.label,
            )
          : l10n.portionSheetSaved,
      failure: adding ? l10n.planBuilderAddFailed : l10n.failedSave,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final existing = widget.existing;
    final preview = _item();
    return Form(
      key: _form,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: InkSheetScaffold(
        title: existing == null
            ? l10n.portionSheetTitle(widget.label)
            : l10n.portionSheetEditTitle,
        subtitle: existing?.displayName(l10n),
        primary: InkButton(
          label: existing == null
              ? l10n.planBuilderAddTo(widget.label)
              : l10n.actionSave,
          expand: true,
          busy: _busy,
          onPressed: preview == null ? null : () => launchInk(context, _save),
        ),
        children: [
          if (!_isFood) ...[
            Text(l10n.portionSheetGroup, style: t.captionStrong),
            const SizedBox(height: InkSpace.s2),
            Wrap(
              spacing: InkSpace.s2,
              runSpacing: InkSpace.s2,
              children: [
                for (final g in ExchangeGroup.values)
                  InkChip(
                    label: g.label(l10n),
                    leadingDot: groupColor(g, c),
                    selected: _group == g,
                    onTap: () => setState(() => _group = g),
                  ),
              ],
            ),
            if (_group == null)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: InkSpace.s2),
                child: Text(
                  l10n.portionSheetPickGroup,
                  style: t.caption.copyWith(color: c.inkMuted),
                ),
              ),
            const SizedBox(height: InkSpace.s5),
          ],
          InkStepper(
            label: l10n.planBuilderPortionsLabel,
            unit: l10n.planBuilderPortionUnit,
            value: _count,
            step: 0.5,
            min: 0.5,
            max: maxItemPortions,
            decimals: 1,
            onChanged: (v) => setState(() => _count = v),
          ),
          if (preview != null) ...[
            const SizedBox(height: InkSpace.s4),
            // Wraps: at large text the macros go under the calories.
            Wrap(
              spacing: InkSpace.s3,
              runSpacing: InkSpace.s2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  l10n.planBuilderKcalValue((preview.kcal ?? 0).round()),
                  style: t.number,
                ),
                MacroDots(grams: preview.macros),
              ],
            ),
          ],
          const SizedBox(height: InkSpace.s5),
          InkField(
            label: l10n.portionSheetNote,
            controller: _note,
            hint: l10n.portionSheetNoteHint,
            maxLines: 2,
            textInputAction: TextInputAction.done,
            validator: (v) =>
                v.trim().length > _maxNote ? l10n.fieldTooLong : null,
          ),
          if (existing == null) ...[
            const SizedBox(height: InkSpace.s4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: InkButton.ghost(
                label: l10n.portionSheetSpecificFood,
                icon: InkIcons.search,
                onPressed: () =>
                    Navigator.of(context).pop(_SpecificFood(_group)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
