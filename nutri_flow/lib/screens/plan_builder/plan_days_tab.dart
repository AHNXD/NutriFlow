import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/meal_type.dart';
import '../../models/plan_day.dart';
import '../../models/plan_meal.dart';
import '../../models/recipe.dart';
import '../../providers/plan_providers.dart';
import '../../providers/recipe_providers.dart';
import '../../providers/tips_providers.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../ui/buttons.dart';
import '../../ui/content_width.dart';
import '../../ui/dialogs.dart';
import '../../ui/fields.dart';
import '../../ui/form_surfaces.dart';
import '../../ui/layout.dart';
import '../../ui/page.dart';
import '../../ui/panel.dart';
import '../../ui/states.dart';
import '../../ui/ui_strings.dart';
import 'meal_editor_page.dart';

/// Which day is open, per plan. Lives above the layouts so rotating a
/// tablet or resizing a window keeps the same day open.
final selectedDayProvider = StateProvider.autoDispose.family<int, String>(
  (ref, planId) => 0,
);

/// How many of the five slots have at least one meal.
int filledSlots(PlanDay day) => MealType.planMealTypes
    .where((t) => day.meals.any((m) => m.mealType == t))
    .length;

/// A day's progress: every slot filled, some, or none.
enum DayProgress { complete, partial, empty }

DayProgress progressOf(PlanDay day) {
  final n = filledSlots(day);
  if (n == 0) return DayProgress.empty;
  return n == MealType.planMealTypes.length
      ? DayProgress.complete
      : DayProgress.partial;
}

String fillLabel(PlanDay day) {
  final n = filledSlots(day);
  final total = MealType.planMealTypes.length;
  return n == 0 ? 'لا وجبات بعد' : '$n من $total وجبات';
}

/// The Days tab. Phones and tablets in portrait step through days one at a
/// time; tablets in landscape show the list of days beside the open one.
class PlanDaysTab extends ConsumerWidget {
  const PlanDaysTab({super.key, required this.planId, required this.days});

  final String planId;
  final List<PlanDay> days;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (days.isEmpty) {
      return SingleChildScrollView(
        child: ContentWidth(
          size: ContentSize.form,
          top: context.metrics.s4,
          child: const Panel(
            children: [
              StateMessage(
                icon: Icons.calendar_today_outlined,
                title: 'لا أيام في هذه الخطة',
                body:
                    'تُنشأ الأيام مع الخطة حسب عدد الأيام المحدد عند إنشائها.',
              ),
            ],
          ),
        ),
      );
    }
    final selected = ref
        .watch(selectedDayProvider(planId))
        .clamp(0, days.length - 1);
    void select(int i) =>
        ref.read(selectedDayProvider(planId).notifier).state = i;
    final day = days[selected];

    return LayoutBuilder(
      builder: (context, constraints) {
        final twoPane = WindowSize.forWidth(
          constraints.maxWidth,
        ).canShowTwoPanes;
        if (twoPane) {
          return TwoPane(
            start: _DayList(days: days, selected: selected, onSelected: select),
            end: _DayEditor(key: ValueKey(day.id), planId: planId, day: day),
          );
        }
        return Column(
          children: [
            ContentWidth(
              size: ContentSize.form,
              top: context.metrics.s3,
              child: _DayStepper(
                days: days,
                selected: selected,
                onSelected: select,
              ),
            ),
            Expanded(
              child: _DayEditor(
                key: ValueKey(day.id),
                planId: planId,
                day: day,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// ‹ اليوم 3 من 7 › — previous and next; the label opens every day.
class _DayStepper extends StatelessWidget {
  const _DayStepper({
    required this.days,
    required this.selected,
    required this.onSelected,
  });

  final List<PlanDay> days;
  final int selected;
  final ValueChanged<int> onSelected;

  Future<void> _pick(BuildContext context) async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      builder: (context) => _DayPickerSheet(days: days, selected: selected),
    );
    if (picked != null) onSelected(picked);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final day = days[selected];
    return DecoratedBox(
      decoration: panelDecoration(context),
      child: Row(
        children: [
          AppIconButton(
            // chevron_left mirrors in RTL: it points to the start (previous).
            icon: Icons.chevron_left,
            tooltip: 'اليوم السابق',
            onPressed: selected > 0 ? () => onSelected(selected - 1) : null,
          ),
          Expanded(
            child: Semantics(
              button: true,
              label:
                  'اليوم ${day.dayNumber} من ${days.length}، ${fillLabel(day)}. اختيار يوم آخر',
              excludeSemantics: true,
              child: InkWell(
                borderRadius: m.controlRadius,
                onTap: () => _pick(context),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: m.hitTarget),
                  child: Padding(
                    padding: EdgeInsetsDirectional.symmetric(vertical: m.s1),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'اليوم ${day.dayNumber} من ${days.length}',
                              style: context.text.titleMedium,
                            ),
                            SizedBox(width: m.s1),
                            Icon(
                              Icons.expand_more,
                              size: m.iconMedium,
                              color: p.inkMuted,
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            DayProgressGlyph(
                              progress: progressOf(day),
                              small: true,
                            ),
                            SizedBox(width: m.s1),
                            Text(fillLabel(day), style: context.text.bodySmall),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          AppIconButton(
            icon: Icons.chevron_right,
            tooltip: 'اليوم التالي',
            onPressed: selected < days.length - 1
                ? () => onSelected(selected + 1)
                : null,
          ),
        ],
      ),
    );
  }
}

class _DayPickerSheet extends StatelessWidget {
  const _DayPickerSheet({required this.days, required this.selected});

  final List<PlanDay> days;
  final int selected;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetHeader(title: 'أيام الخطة'),
        Flexible(
          child: ListView.separated(
            shrinkWrap: true,
            padding: EdgeInsetsDirectional.only(bottom: m.s4),
            itemCount: days.length,
            separatorBuilder: (_, _) => const PanelDivider(),
            itemBuilder: (context, i) => _DayRow(
              day: days[i],
              selected: i == selected,
              onTap: () => Navigator.of(context).pop(i),
            ),
          ),
        ),
      ],
    );
  }
}

/// A day in a list: name, how full it is, and its progress glyph.
class _DayRow extends StatelessWidget {
  const _DayRow({
    super.key,
    required this.day,
    required this.selected,
    required this.onTap,
  });

  final PlanDay day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppListRow(
      title: 'اليوم ${day.dayNumber}',
      subtitle: fillLabel(day),
      selected: selected,
      showChevron: false,
      leading: DayProgressGlyph(progress: progressOf(day)),
      onTap: onTap,
    );
  }
}

/// Complete, partial or empty — told apart by shape (filled check, part
/// ring, open ring) in neutral tones, with the state spoken aloud. Selection
/// stays the only thing drawn in the accent.
class DayProgressGlyph extends StatelessWidget {
  const DayProgressGlyph({
    super.key,
    required this.progress,
    this.small = false,
  });

  final DayProgress progress;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final (icon, color, label) = switch (progress) {
      DayProgress.complete => (Icons.check_circle, p.ink, 'مكتمل'),
      DayProgress.partial => (Icons.incomplete_circle, p.inkMuted, 'غير مكتمل'),
      DayProgress.empty => (Icons.radio_button_unchecked, p.inkMuted, 'فارغ'),
    };
    return Icon(
      icon,
      size: small ? m.iconSmall : m.iconMedium,
      color: color,
      semanticLabel: label,
    );
  }
}

/// The list of days beside the open day on wide windows. Up and down arrow
/// keys move between days.
class _DayList extends StatelessWidget {
  const _DayList({
    required this.days,
    required this.selected,
    required this.onSelected,
  });

  final List<PlanDay> days;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowDown): () {
          if (selected < days.length - 1) onSelected(selected + 1);
        },
        const SingleActivator(LogicalKeyboardKey.arrowUp): () {
          if (selected > 0) onSelected(selected - 1);
        },
      },
      child: Focus(
        child: ColoredBox(
          color: context.palette.surface,
          child: ListView.separated(
            padding: EdgeInsetsDirectional.symmetric(vertical: m.s2),
            itemCount: days.length,
            separatorBuilder: (_, _) => const PanelDivider(),
            itemBuilder: (context, i) => _DayRow(
              key: ValueKey(days[i].id),
              day: days[i],
              selected: i == selected,
              onTap: () => onSelected(i),
            ),
          ),
        ),
      ),
    );
  }
}

/// One day: its heading message, then the five meal slots — one row each,
/// so a whole day fits on a phone screen.
class _DayEditor extends ConsumerWidget {
  const _DayEditor({super.key, required this.planId, required this.day});

  final String planId;
  final PlanDay day;

  Future<void> _editMessage(BuildContext context) async {
    final saved = await showEditorSheet<bool>(
      context,
      builder: (_) => _MessageSheet(planId: planId, day: day),
    );
    if (saved == true && context.mounted) {
      showFeedback(context, 'حُفظت رسالة اليوم ${day.dayNumber}.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = context.metrics;
    final p = context.palette;
    final message = day.motivationalText?.trim() ?? '';
    // Watched, not read: meal names appear as soon as the bank loads.
    final recipes = ref.watch(recipeListProvider);
    final names = {
      for (final r in recipes.valueOrNull ?? const <Recipe>[]) r.id: r.name,
    };
    final namesLoading = recipes.isLoading && !recipes.hasValue;

    return SingleChildScrollView(
      child: ContentWidth(
        size: ContentSize.form,
        bottom: m.s12,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'رسالة اليوم'),
            Panel(
              children: [
                AppListRow(
                  title: message.isEmpty ? 'اختيار رسالة لهذا اليوم' : message,
                  titleStyle: message.isEmpty
                      ? context.text.labelLarge?.copyWith(color: p.accent)
                      : context.text.bodyLarge,
                  semanticLabel: message.isEmpty
                      ? 'رسالة اليوم: لم تُختر. اختيار رسالة'
                      : 'رسالة اليوم: $message. تغيير الرسالة',
                  showChevron: false,
                  onTap: () => _editMessage(context),
                ),
              ],
            ),
            const SectionHeader(title: 'الوجبات'),
            Panel(
              children: [
                for (final type in MealType.planMealTypes)
                  for (final row in _rowsFor(type))
                    _SlotRow(
                      key: ValueKey(row.meal?.id ?? 'empty-${type.value}'),
                      planId: planId,
                      day: day,
                      type: type,
                      meal: row.meal,
                      showLabel: row.first,
                      name: row.meal == null
                          ? null
                          : _name(row.meal!, names, namesLoading),
                    ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<({PlanMeal? meal, bool first})> _rowsFor(MealType type) {
    final meals = day.meals.where((x) => x.mealType == type).toList();
    if (meals.isEmpty) return [(meal: null, first: true)];
    return [
      for (var i = 0; i < meals.length; i++) (meal: meals[i], first: i == 0),
    ];
  }

  String _name(PlanMeal meal, Map<String, String> names, bool loading) {
    if (meal.customName != null && meal.customName!.trim().isNotEmpty) {
      return meal.customName!;
    }
    if (meal.recipeId == null) return 'وجبة';
    return names[meal.recipeId] ?? (loading ? '…' : 'وصفة محذوفة من البنك');
  }
}

/// One row of the day: the slot's name in a leading column (on the slot's
/// first row only), then the meal — or, for an empty slot, the action that
/// adds one. Tapping a meal opens it; ⋯ holds the other actions.
class _SlotRow extends ConsumerWidget {
  const _SlotRow({
    super.key,
    required this.planId,
    required this.day,
    required this.type,
    required this.meal,
    required this.showLabel,
    required this.name,
  });

  final String planId;
  final PlanDay day;
  final MealType type;
  final PlanMeal? meal;
  final bool showLabel;
  final String? name;

  Future<void> _open(BuildContext context, {PlanMeal? existing}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MealEditorPage(
          planId: planId,
          planDayId: day.id,
          dayNumber: day.dayNumber,
          mealType: existing?.mealType ?? type,
          existing: existing,
        ),
      ),
    );
    if (saved == true && context.mounted) {
      showFeedback(
        context,
        existing == null ? 'أُضيفت الوجبة.' : 'حُفظت الوجبة.',
      );
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    PlanMeal meal,
  ) async {
    final notifier = ref.read(planDetailProvider(planId).notifier);
    final ok = await runWithFeedback(
      context,
      () => notifier.deleteMeal(day.id, meal.id),
      failure: UiStrings.deleteFailed,
    );
    if (!ok || !context.mounted) return;
    showFeedback(
      context,
      'حُذفت الوجبة من ${type.labelAr} اليوم ${day.dayNumber}.',
      kind: FeedbackKind.info,
      actionLabel: UiStrings.undo,
      // Undo re-adds the same meal as a new row.
      onAction: () => notifier.saveMeal(
        PlanMeal(
          id: 'new-${meal.id}',
          planDayId: meal.planDayId,
          mealType: meal.mealType,
          recipeId: meal.recipeId,
          customName: meal.customName,
          customIngredients: meal.customIngredients,
          customSteps: meal.customSteps,
          customImageUrl: meal.customImageUrl,
          sortOrder: meal.sortOrder,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final m = context.metrics;
    final slot = type.labelAr;
    final label = SizedBox(
      width: m.thumb + m.s4,
      child: showLabel
          ? Text(
              slot,
              style: context.text.labelMedium?.copyWith(color: p.inkMuted),
            )
          : null,
    );
    final current = meal;

    if (current == null) {
      return AppListRow(
        leading: label,
        title: '+ إضافة $slot',
        titleStyle: context.text.labelLarge?.copyWith(color: p.accent),
        semanticLabel: '$slot: لا وجبة. إضافة $slot',
        showChevron: false,
        onTap: () => _open(context),
      );
    }

    return AppListRow(
      leading: label,
      title: name ?? '…',
      titleStyle: context.text.bodyLarge,
      subtitle: current.customIngredients != null
          ? 'كمية معدّلة لهذه الحالة'
          : null,
      semanticLabel: '$slot: $name. تعديل الوجبة',
      showChevron: false,
      onTap: () => _open(context, existing: current),
      menu: RowMenu(
        tooltip: 'خيارات $name',
        items: [
          RowMenuItem(
            label: 'تعديل الوجبة',
            icon: Icons.edit_outlined,
            onSelected: () => _open(context, existing: current),
          ),
          RowMenuItem(
            label: 'إضافة وجبة أخرى إلى $slot',
            icon: Icons.add,
            onSelected: () => _open(context),
          ),
          RowMenuItem(
            label: 'حذف الوجبة',
            icon: Icons.delete_outline,
            destructive: true,
            onSelected: () => _delete(context, ref, current),
          ),
        ],
      ),
    );
  }
}

/// Choose the day's heading: type one, or pick one from the bank.
class _MessageSheet extends ConsumerStatefulWidget {
  const _MessageSheet({required this.planId, required this.day});

  final String planId;
  final PlanDay day;

  @override
  ConsumerState<_MessageSheet> createState() => _MessageSheetState();
}

class _MessageSheetState extends ConsumerState<_MessageSheet> {
  late final _text = TextEditingController(
    text: widget.day.motivationalText ?? '',
  );
  final _form = AppFormController();

  @override
  void dispose() {
    _text.dispose();
    _form.dispose();
    super.dispose();
  }

  Future<Object?> _save() async {
    final text = _text.text.trim();
    final ok = await runWithFeedback(
      context,
      () => ref
          .read(planDetailProvider(widget.planId).notifier)
          .setDayMotivationalText(widget.day.id, text.isEmpty ? null : text),
    );
    return ok ? true : null;
  }

  @override
  Widget build(BuildContext context) {
    final bank = ref.watch(motivationalMessageListProvider);
    return EditorSheet(
      title: 'رسالة اليوم ${widget.day.dayNumber}',
      submitLabel: 'حفظ الرسالة',
      controller: _form,
      onSubmit: _save,
      children: [
        AppTextField(
          label: 'نص الرسالة',
          controller: _text,
          maxLines: 3,
          minLines: 2,
          showOptional: false,
          helper:
              'تظهر عنوانًا لهذا اليوم في ملف الخطة. اتركه فارغًا لإزالة الرسالة.',
          keyboardType: TextInputType.multiline,
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'أو اختيار من البنك', top: 0),
            bank.when(
              skipLoadingOnRefresh: true,
              loading: () => const DelayedReveal(
                child: Panel(
                  children: [SkeletonRows(count: 3, withLeading: false)],
                ),
              ),
              error: (e, _) => Panel(
                children: [
                  ErrorMessage(
                    error: e,
                    onRetry: () =>
                        ref.invalidate(motivationalMessageListProvider),
                  ),
                ],
              ),
              data: (messages) => messages.isEmpty
                  ? const Panel(
                      children: [
                        StateMessage(
                          title: 'لا رسائل في البنك بعد',
                          body:
                              'أضف رسائل تحفيزية من قسم البنوك لتختار منها هنا في كل خطة.',
                        ),
                      ],
                    )
                  : ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _text,
                      builder: (context, value, _) => RadioGroup<String>(
                        groupValue: value.text.trim(),
                        onChanged: (text) {
                          if (text == null) return;
                          _text.text = text;
                          _form.markDirty();
                        },
                        child: Panel(
                          children: [
                            for (final msg in messages)
                              RadioRow<String>(
                                value: msg.text,
                                label: msg.text,
                              ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ],
    );
  }
}
