import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/core/text/ascii_digits.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/data/providers/exchange_food_providers.dart';
import 'package:nutri_flow/data/repositories/exchange_food_repository.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/charts/bars.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/figures.dart';
import 'package:nutri_flow/widgets/food/exchange_groups.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:uuid/uuid.dart';

/// The group a food is mostly made of: the allocation with most exchanges.
ExchangeGroup? mainGroup(ExchangeFood f) {
  if (f.allocations.isEmpty) return null;
  final sorted = [...f.allocations]..sort((a, b) => b.count.compareTo(a.count));
  return sorted.first.group;
}

/// A coloured block with the group's glyph: the food's "art", no images.
class GroupArt extends StatelessWidget {
  const GroupArt({
    required this.group,
    super.key,
    this.height = 96,
    this.radius = const BorderRadius.vertical(top: InkSpace.card),
  });

  final ExchangeGroup? group;
  final double height;
  final BorderRadius radius;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final group = this.group;
    final color = group == null ? c.inkMuted : groupColor(group, c);
    return ExcludeSemantics(
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: radius,
        ),
        alignment: AlignmentDirectional.bottomStart,
        padding: const EdgeInsetsDirectional.all(InkSpace.s3),
        child: InkIcon(
          group == null ? InkIcons.apple : groupIcon(group),
          size: height * 0.42,
          color: color,
        ),
      ),
    );
  }
}

/// Three dots in macro colours, each with its grams.
class MacroDots extends StatelessWidget {
  const MacroDots({required this.grams, super.key});

  final MacroGrams grams;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final t = context.type;
    return Semantics(
      label: l10n.foodMacroDotsSemantics(
        Format.num(grams.protein),
        Format.num(grams.carb),
        Format.num(grams.fat),
      ),
      excludeSemantics: true,
      child: Wrap(
        spacing: InkSpace.s3,
        runSpacing: InkSpace.s1,
        children: [
          for (final (m, g) in [
            (Macro.protein, grams.protein),
            (Macro.carbs, grams.carb),
            (Macro.fat, grams.fat),
          ])
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: m.fill(c),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 3),
                Text(Format.num(g), style: t.numberSmall),
              ],
            ),
        ],
      ),
    );
  }
}

/// "Save to my bank" on a public food: a private copy, once. Shows its
/// saved state (icon and words), so a second tap does nothing new.
class SaveFoodButton extends StatelessWidget {
  const SaveFoodButton({required this.saved, required this.onSave, super.key});

  final bool saved;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    return InkIconButton(
      icon: saved ? InkIcons.bookmarkCheck : InkIcons.bookmark,
      tooltip: saved ? l10n.foodSavedInMyBank : l10n.foodSaveToMyBank,
      color: saved ? c.primary : c.ink,
      onPressed: saved ? null : onSave,
    );
  }
}

/// Saves a public food into the caller's bank, with feedback. Never
/// throws: a failure is shown as a snackbar and returns false. A food
/// withdrawn since the list loaded (made private, deleted or hidden)
/// leaves the list and is named as no longer available, since a retry
/// can never succeed.
Future<bool> saveFoodToMyBank(
  BuildContext context,
  WidgetRef ref,
  String place,
  ExchangeFood food,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  var withdrawn = false;
  final ok = await runInk(
    context,
    () async {
      try {
        await ref.read(publicFoodsProvider(place).notifier).save(food);
      } on FoodNoLongerSharedException {
        withdrawn = true;
        rethrow;
      }
    },
    success: l10n.foodSavedToYourBank(food.name),
    failure: l10n.failedSave,
  );
  if (withdrawn) {
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(l10n.foodNoLongerShared(food.name))),
      );
  }
  return ok;
}

/// The short name a food's macro goes by under its grams.
String _macroName(Macro m, AppLocalizations l10n) => switch (m) {
  Macro.protein => l10n.macroProtein,
  Macro.carbs => l10n.foodMacroCarbsShort,
  Macro.fat => l10n.macroFat,
};

MacroGrams _scale(MacroGrams g, double f) =>
    MacroGrams(carb: g.carb * f, protein: g.protein * f, fat: g.fat * f);

/// A food's detail: the portion slider recomputes every value live.
/// Other dietitians' public foods open read-only, with their owner and
/// "Save to my bank" ([place] is the search they came from).
Future<void> showFoodSheet(
  BuildContext context,
  ExchangeFood food, {
  String place = 'bank',
}) => showInkSheet<void>(
  context,
  builder: (_) => _FoodSheet(food: food, place: place),
);

class _FoodSheet extends ConsumerStatefulWidget {
  const _FoodSheet({required this.food, required this.place});
  final ExchangeFood food;
  final String place;
  @override
  ConsumerState<_FoodSheet> createState() => _FoodSheetState();
}

class _FoodSheetState extends ConsumerState<_FoodSheet> {
  double _portions = 1;

  /// A delete is running: the sheet's actions wait for it, so the food
  /// is not opened for editing while it is being removed.
  bool _deleting = false;

  /// Asks, then deletes. Never throws: [runInk] says a failure.
  Future<void> _delete() async {
    final f = widget.food;
    final l10n = AppLocalizations.of(context);
    final nav = Navigator.of(context);
    final ok = await confirmInk(
      context,
      title: l10n.foodDeleteTitle(f.name),
      body: l10n.foodDeleteBody,
      confirmLabel: l10n.foodDeleteConfirm,
    );
    if (!ok || !mounted) return;
    setState(() => _deleting = true);
    final done = await runInk(
      context,
      () => ref.read(exchangeFoodListProvider.notifier).delete(f.id),
      success: l10n.foodDeleted(f.name),
      failure: l10n.failedDelete,
    );
    // Dismissed while deleting: the route on top is no longer this sheet.
    if (!mounted) return;
    setState(() => _deleting = false);
    if (done) nav.pop();
  }

  void _onDelete() => unawaited(_delete());

  void _onEdit(ExchangeFood f) {
    Navigator.of(context).pop();
    // This sheet is still mounted while it animates out, so its context
    // can open the form in its place.
    unawaited(showFoodFormSheet(context, existing: f));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final t = context.type;
    // The saved state follows the list it came from.
    final f = widget.food.isMine
        ? widget.food
        : ref
                  .watch(publicFoodsProvider(widget.place))
                  .valueOrNull
                  ?.items
                  .where((x) => x.id == widget.food.id)
                  .firstOrNull ??
              widget.food;
    final base = f.macros();
    final g = _scale(base, _portions);
    final group = mainGroup(f);
    final measure = [
      if (f.householdMeasure case final m? when m.isNotEmpty) m,
      if (f.grams case final grams?) l10n.foodGramsAmount(Format.num(grams)),
    ].join(' · ');
    final owner = switch (f.ownerName) {
      final name? when !f.isMine => l10n.foodOwnedBy(name),
      _ when f.visibility == FoodVisibility.public && f.hidden =>
        l10n.foodHiddenByAdminLong,
      _ when f.visibility == FoodVisibility.public => l10n.foodPublicLong,
      _ => l10n.foodPrivateLong,
    };
    return InkSheetScaffold(
      title: f.name,
      subtitle: [
        if (measure.isNotEmpty) l10n.foodPortionMeasure(measure),
        owner,
      ].join('\n'),
      trailing: f.isMine
          ? InkIconButton(
              icon: InkIcons.trash,
              tooltip: l10n.foodDeleteNamed(f.name),
              color: c.dangerText,
              onPressed: _deleting ? null : _onDelete,
            )
          : null,
      primary: f.isMine
          ? InkButton(
              label: l10n.foodEdit,
              icon: InkIcons.edit,
              expand: true,
              onPressed: _deleting ? null : () => _onEdit(f),
            )
          : InkButton(
              label: f.isSaved ? l10n.foodSavedInMyBank : l10n.foodSaveToMyBank,
              icon: f.isSaved ? InkIcons.bookmarkCheck : InkIcons.bookmark,
              expand: true,
              onPressed: f.isSaved
                  ? null
                  : () => unawaited(
                      saveFoodToMyBank(context, ref, widget.place, f),
                    ),
            ),
      children: [
        GroupArt(group: group, height: 120, radius: InkSpace.cardRadius),
        const SizedBox(height: InkSpace.s5),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            CountUp(
              value: g.kcal,
              style: t.hero,
              semanticsSuffix: ' ${l10n.unitKcal}',
            ),
            const SizedBox(width: InkSpace.s2),
            Expanded(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(bottom: InkSpace.s2),
                child: Text(
                  _portions == 1
                      ? l10n.foodKcalInOnePortion
                      : l10n.foodKcalInPortions(Format.num(_portions)),
                  style: t.body.copyWith(color: c.inkMuted),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: InkSpace.s3),
        MacroSplitBar(
          shares: {
            Macro.protein: g.protein * 4,
            Macro.carbs: g.carb * 4,
            Macro.fat: g.fat * 9,
          },
        ),
        const SizedBox(height: InkSpace.s3),
        Row(
          children: [
            for (final (m, v) in [
              (Macro.protein, g.protein),
              (Macro.carbs, g.carb),
              (Macro.fat, g.fat),
            ])
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CountUp(
                      value: v,
                      decimals: 1,
                      suffix: ' ${l10n.unitGrams}',
                      style: t.number.copyWith(color: m.text(c)),
                    ),
                    Text(
                      _macroName(m, l10n),
                      style: t.caption.copyWith(color: c.inkMuted),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: InkSpace.s5),
        Text(l10n.foodPortionCount, style: t.captionStrong),
        Slider(
          value: _portions,
          min: 0.5,
          max: 4,
          divisions: 7,
          label: Format.num(_portions),
          semanticFormatterCallback: (v) => v == 1
              ? l10n.foodOnePortion
              : l10n.foodPortionsValue(Format.num(v)),
          onChanged: (v) => setState(() => _portions = v),
        ),
        const SizedBox(height: InkSpace.s2),
        Text(l10n.foodExchangesPerPortion, style: t.captionStrong),
        const SizedBox(height: InkSpace.s2),
        Wrap(
          spacing: InkSpace.s3,
          runSpacing: InkSpace.s2,
          children: [
            for (final a in f.allocations)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkIcon(
                    groupIcon(a.group),
                    size: InkSpace.iconSmall,
                    color: groupColor(a.group, c),
                  ),
                  const SizedBox(width: InkSpace.s1),
                  Text(a.label(l10n), style: t.body),
                ],
              ),
          ],
        ),
        if (f.notes case final notes? when notes.trim().isNotEmpty) ...[
          const SizedBox(height: InkSpace.s4),
          Text(notes, style: t.body.copyWith(color: c.inkMuted)),
        ],
      ],
    );
  }
}

/// Adds or edits a food. At least one exchange is required: a food worth
/// nothing cannot be priced into a plan.
Future<void> showFoodFormSheet(
  BuildContext context, {
  ExchangeFood? existing,
}) => showInkSheet<void>(
  context,
  fullHeight: true,
  builder: (_) => _FoodForm(existing: existing),
);

class _FoodForm extends ConsumerStatefulWidget {
  const _FoodForm({this.existing});
  final ExchangeFood? existing;
  @override
  ConsumerState<_FoodForm> createState() => _FoodFormState();
}

class _FoodFormState extends ConsumerState<_FoodForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _measure = TextEditingController(
    text: widget.existing?.householdMeasure ?? '',
  );
  late final _grams = TextEditingController(
    text: switch (widget.existing?.grams) {
      final grams? => Format.num(grams),
      null => '',
    },
  );
  late final _notes = TextEditingController(text: widget.existing?.notes ?? '');
  late final Map<ExchangeGroup, double> _counts = {
    for (final g in ExchangeGroup.values)
      g:
          widget.existing?.allocations
              .where((a) => a.group == g)
              .fold<double>(0, (s, a) => s + a.count) ??
          0,
  };

  /// A copy saved from someone's public food stays private: sharing it
  /// again would republish their food under this name, past an admin's
  /// hide (exchange_foods_copy_private).
  late final bool _isCopy = widget.existing?.sourceFoodId != null;
  late FoodVisibility _visibility = _isCopy
      ? FoodVisibility.private
      : widget.existing?.visibility ?? FoodVisibility.private;
  bool _busy = false;
  bool _showCountError = false;

  @override
  void dispose() {
    for (final c in [_name, _measure, _grams, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _hasAny => _counts.values.any((v) => v > 0);

  ExchangeFood _value() => ExchangeFood(
    id: widget.existing?.id ?? const Uuid().v4(),
    name: _name.text.trim(),
    householdMeasure: _measure.text.trim().isEmpty
        ? null
        : _measure.text.trim(),
    grams: _parseGrams(_grams.text),
    allocations: [
      for (final e in _counts.entries)
        if (e.value > 0) ExchangeAllocation(group: e.key, count: e.value),
    ],
    notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    visibility: _visibility,
  );

  /// A weight a plan can hold: plain decimal digits, above zero. Not
  /// double.tryParse alone, which also reads '-50', 'NaN', 'Infinity' and
  /// '1e999' (infinite), none of which can be saved or sent as JSON.
  static double? _parseGrams(String text) {
    final t = asciiDigits(text.trim());
    if (!RegExp(r'^(\d+(\.\d*)?|\.\d+)$').hasMatch(t)) return null;
    final v = double.parse(t);
    return v.isFinite && v > 0 ? v : null;
  }

  /// Validates and saves. Never throws: [runInk] says a failure.
  Future<void> _save() async {
    final fieldsOk = _form.currentState?.validate() ?? false;
    setState(() => _showCountError = !_hasAny);
    if (!fieldsOk || !_hasAny) return;
    setState(() => _busy = true);
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(exchangeFoodListProvider.notifier);
    final food = _value();
    final nav = Navigator.of(context);
    final ok = await runInk(
      context,
      () => widget.existing == null
          ? notifier.create(food)
          : notifier.updateFood(food),
      success: widget.existing == null
          ? l10n.foodAdded(food.name)
          : l10n.foodSaved(food.name),
      failure: l10n.foodSaveFailed,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) nav.pop();
  }

  void _onSave() => unawaited(_save());

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final preview = _value().macros();
    return Form(
      key: _form,
      child: InkSheetScaffold(
        title: widget.existing == null ? l10n.actionNewFood : l10n.foodEdit,
        subtitle: l10n.foodFormSubtitle,
        primary: InkButton(
          label: widget.existing == null
              ? l10n.foodAddAction
              : l10n.foodSaveAction,
          expand: true,
          busy: _busy,
          onPressed: _onSave,
        ),
        children: [
          InkField(
            label: l10n.foodNameLabel,
            controller: _name,
            required: true,
            hint: l10n.foodNameHint,
            // What a plan's copy of the food accepts.
            inputFormatters: [LengthLimitingTextInputFormatter(200)],
          ),
          const SizedBox(height: InkSpace.s4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: InkField(
                  label: l10n.foodMeasureLabel,
                  controller: _measure,
                  hint: l10n.foodMeasureHint,
                ),
              ),
              const SizedBox(width: InkSpace.s3),
              Expanded(
                flex: 2,
                child: InkField(
                  label: l10n.labelWeight,
                  controller: _grams,
                  suffix: l10n.unitGrams,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: const [AsciiDigitsFormatter()],
                  validator: (v) => v.trim().isEmpty || _parseGrams(v) != null
                      ? null
                      : l10n.foodWeightInvalid,
                ),
              ),
            ],
          ),
          const SizedBox(height: InkSpace.s6),
          Text(l10n.foodExchangesQuestion, style: t.section),
          const SizedBox(height: InkSpace.s3),
          LayoutBuilder(
            builder: (context, box) {
              final cols =
                  box.maxWidth >= 330 &&
                      MediaQuery.textScalerOf(context).scale(16) <= 22
                  ? 2
                  : 1;
              final w = (box.maxWidth - InkSpace.s2 * (cols - 1)) / cols;
              return Wrap(
                spacing: InkSpace.s2,
                runSpacing: InkSpace.s2,
                children: [
                  for (final g in ExchangeGroup.values)
                    SizedBox(
                      width: w,
                      child: InkStepper(
                        label: g.label(l10n),
                        unit: l10n.coreCalcUnitExchange,
                        value: _counts[g],
                        step: 0.5,
                        decimals: 1,
                        max: 20,
                        compact: true,
                        onChanged: (v) => setState(() {
                          _counts[g] = v ?? 0;
                          if (_hasAny) _showCountError = false;
                        }),
                      ),
                    ),
                ],
              );
            },
          ),
          if (_showCountError)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: InkSpace.s2),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  l10n.foodExchangeRequired,
                  style: t.bodyStrong.copyWith(color: c.dangerText),
                ),
              ),
            ),
          const SizedBox(height: InkSpace.s4),
          Row(
            children: [
              Text(l10n.foodKcalAmount(preview.kcal.round()), style: t.number),
              const SizedBox(width: InkSpace.s3),
              Expanded(child: MacroDots(grams: preview)),
            ],
          ),
          const SizedBox(height: InkSpace.s6),
          InkField(
            label: l10n.labelNotes,
            controller: _notes,
            minLines: 2,
            maxLines: 4,
          ),
          const SizedBox(height: InkSpace.s6),
          Text(l10n.foodWhoSees, style: t.section),
          const SizedBox(height: InkSpace.s3),
          if (!_isCopy) ...[
            InkSegmented<FoodVisibility>(
              semanticLabel: l10n.foodWhoSeesSemantics,
              segments: [
                (FoodVisibility.private, l10n.labelPrivate),
                (FoodVisibility.public, l10n.labelPublic),
              ],
              selected: _visibility,
              onChanged: (v) => setState(() => _visibility = v),
            ),
            const SizedBox(height: InkSpace.s2),
          ],
          Text(
            _isCopy
                ? l10n.foodCopyNote
                // Only an admin unhides: the toggle cannot bring it back.
                : _visibility == FoodVisibility.public &&
                      (widget.existing?.hidden ?? false)
                ? l10n.foodHiddenNote
                : _visibility == FoodVisibility.public
                ? l10n.foodPublicNote
                : l10n.foodPrivateNote,

            style: t.caption.copyWith(color: c.inkMuted),
          ),
        ],
      ),
    );
  }
}
