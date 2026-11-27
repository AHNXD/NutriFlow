import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/models/plan_targets.dart';
import 'package:nutri_flow/core/nutrition/body_metrics.dart';
import 'package:nutri_flow/core/nutrition/calc_step.dart';
import 'package:nutri_flow/core/nutrition/energy_calculator.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/core/nutrition/nutrition_math.dart';
import 'package:nutri_flow/core/text/format.dart';
import 'package:nutri_flow/l10n/app_calc_text.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/routing/routes.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/charts/bars.dart';
import 'package:nutri_flow/widgets/charts/ring.dart';
import 'package:nutri_flow/widgets/controls.dart';
import 'package:nutri_flow/widgets/figures.dart';
import 'package:nutri_flow/widgets/food/exchange_groups.dart';
import 'package:nutri_flow/widgets/ink_icon.dart';
import 'package:nutri_flow/widgets/page.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

/// Pattern: Form, with a live result. One screen, no steps: inputs on top,
/// the ring updating as they change, macros as three editable bars, the
/// daily exchanges, and the working. "Use in a plan" is pinned.
class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({
    super.key,
    this.patient,
    this.latestWeight,
    this.latestHeight,
  });

  /// When opened from a patient, "Use in a plan" starts their plan.
  /// Opened from a patient: inputs start from their record and "Use in a
  /// plan" plans for them.
  final Patient? patient;

  /// Their latest measured weight and its day, if any.
  final DatedValue? latestWeight;

  /// Their latest measured height and its day, if any (it may come from
  /// another visit than the weight). Without one, the record's height.
  final DatedValue? latestHeight;

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _Result {
  _Result({
    required this.estimate,
    required this.other,
    required this.target,
    required this.macro,
    required this.exchanges,
    required this.bmiStep,
    required this.bmi,
  });

  final EnergyEstimate estimate;
  final EnergyEstimate other;
  final double target;
  final (MacroGrams, List<CalcStep>)? macro;
  final ExchangeSolution? exchanges;
  final CalcStep bmiStep;
  final double bmi;

  /// A plan needs a positive daily target. A typed target can be cleared
  /// to 0, and the equations go negative for implausible bodies.
  bool get hasTarget => target.round() > 0;
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  @override
  void initState() {
    super.initState();
    _weight = widget.latestWeight?.value;
    final p = widget.patient;
    _height = widget.latestHeight?.value ?? p?.heightCm;
    if (p == null) return;
    _sex = switch (p.sex) {
      PatientSex.male => Sex.male,
      PatientSex.female => Sex.female,
      null => _sex,
    };
    _age = p.ageOn(DateTime.now())?.toDouble();
    _goal = switch (p.goal) {
      PatientGoal.lose => CalorieGoal.loseSlow,
      PatientGoal.gain => CalorieGoal.gainSlow,
      _ => CalorieGoal.maintain,
    };
  }

  CalcMethod _method = CalcMethod.american;
  Sex _sex = Sex.female;
  double? _age;
  double? _height;
  double? _weight;
  ActivityLevel _activity = ActivityLevel.moderate;
  ChildActivity _childActivity = ChildActivity.lowActive;
  CalorieGoal _goal = CalorieGoal.maintain;

  /// A typed calorie target overrides the goal.
  double? _customTarget;
  double _protein = 30;
  double _carb = 40;
  double _fat = 30;
  double? _milk = 2;
  double? _vegetable = 3;
  double? _fruit = 3;
  MilkFat _milkFat = MilkFat.skim;
  MeatFat _meatFat = MeatFat.lean;

  /// Null follows the method (15 g US, 10 g UK).
  double? _carbPortion;
  bool _showWorking = false;

  /// Age 0 is a real age (an infant, Henry's 0–3 band); only a missing age
  /// is "not entered".
  bool get _hasBody =>
      (_age ?? -1) >= 0 && (_height ?? 0) > 0 && (_weight ?? 0) > 0;
  int get _ageYears => (_age ?? 0).round();
  bool get _isChild => _ageYears < EnergyCalculator.adultFromAge;
  bool get _usesChildActivity =>
      _method == CalcMethod.american && _isChild && IomEer.covers(_ageYears);

  MacroSplit get _split => MacroSplit(
    proteinPercent: _protein,
    carbPercent: _carb,
    fatPercent: _fat,
  );

  double get _portionGrams =>
      _carbPortion ?? _method.carbPortionGrams.toDouble();

  /// Only one activity scale is shown at a time (the child PA scale on the
  /// American path for ages 3–18, the adult scale otherwise), but both
  /// methods are run for the comparison. The hidden method takes the
  /// shown choice, mapped by name, never a default nobody picked.
  ActivityLevel get _adultActivity =>
      _usesChildActivity ? _childActivity.adultLevel : _activity;
  ChildActivity get _childActivityInUse => _usesChildActivity
      ? _childActivity
      : ChildActivity.forAdultLevel(_activity);

  /// Applies a change that can swap which activity scale is shown (method
  /// or age), carrying the shown choice over to the scale that appears.
  void _changeScale(VoidCallback change) => setState(() {
    final wasChild = _usesChildActivity;
    change();
    if (wasChild == _usesChildActivity) return;
    if (wasChild) {
      _activity = _childActivity.adultLevel;
    } else {
      _childActivity = ChildActivity.forAdultLevel(_activity);
    }
  });

  _Result? _compute() {
    if (!_hasBody) return null;
    final text = AppCalcText(AppLocalizations.of(context));
    EnergyEstimate run(CalcMethod m) => EnergyCalculator.estimate(
      text: text,
      method: m,
      sex: _sex,
      weightKg: _weight!,
      heightCm: _height!,
      ageYears: _ageYears,
      activity: _adultActivity,
      childActivity: _childActivityInUse,
    );
    final estimate = run(_method);
    final other = run(_method.other);
    final target = _customTarget ?? (estimate.totalKcal + _goal.delta);
    final macro = _split.isValid && target > 0
        ? MacroGrams.fromSplit(text: text, kcal: target, split: _split)
        : null;
    final exchanges = macro == null
        ? null
        : ExchangeSolver.solve(
            text: text,
            target: macro.$1,
            milkExchanges: _milk ?? 0,
            vegetableExchanges: _vegetable ?? 0,
            fruitExchanges: _fruit ?? 0,
            milkFat: _milkFat,
            meatFat: _meatFat,
            carbPortionGrams: _portionGrams,
          );
    return _Result(
      estimate: estimate,
      other: other,
      target: target,
      macro: macro,
      exchanges: exchanges,
      bmiStep: EnergyCalculator.bmiStep(
        text: text,
        weightKg: _weight!,
        heightCm: _height!,
      ),
      bmi: NutritionMath.bmi(weightKg: _weight!, heightCm: _height!),
    );
  }

  /// The prescription as plan target columns.
  PlanTargets _targets(_Result r) {
    final g = r.macro?.$1;
    return PlanTargets(
      kcal: r.target.round(),
      proteinG: g?.protein.round(),
      carbG: g?.carb.round(),
      fatG: g?.fat.round(),
    );
  }

  /// Why these targets cannot be saved in a plan, or null when they can.
  /// The plan columns refuse values outside [PlanTargets]' ranges.
  static String? _whyNotStorable(PlanTargets targets, AppLocalizations l10n) {
    if (!targets.kcalFitsPlan) {
      return l10n.calculatorKcalOutOfRange(
        PlanTargets.minKcal,
        PlanTargets.maxKcal,
      );
    }
    if (!targets.macrosFitPlan) {
      return l10n.calculatorMacroTooHigh(PlanTargets.maxMacroG);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final r = _compute();
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final targets = r != null && r.hasTarget ? _targets(r) : null;
    final notStorable = targets == null ? null : _whyNotStorable(targets, l10n);

    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                const SliverSafeArea(
                  bottom: false,
                  sliver: SliverToBoxAdapter(child: InkTopBar()),
                ),
                SliverInkWidth(
                  sliver: SliverList.list(
                    children: [
                      Semantics(
                        header: true,
                        child: Text(l10n.calculatorTitle, style: t.title),
                      ),
                      if (widget.patient != null)
                        Text(
                          l10n.calculatorForPatient(widget.patient!.fullName),
                          style: t.bodyStrong.copyWith(color: c.inkMuted),
                        ),
                      const SizedBox(height: InkSpace.s4),
                      InkSegmented<CalcMethod>(
                        semanticLabel: l10n.calculatorMethodLabel,
                        segments: [
                          (CalcMethod.american, l10n.calculatorMethodAmerican),
                          (CalcMethod.british, l10n.calculatorMethodBritish),
                        ],
                        selected: _method,
                        onChanged: (m) => _changeScale(() {
                          _method = m;
                          // A custom portion equal to the new method's own
                          // is that method's default: follow the method.
                          if (_carbPortion == m.carbPortionGrams) {
                            _carbPortion = null;
                          }
                        }),
                      ),
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          top: InkSpace.s2,
                          start: InkSpace.s1,
                        ),
                        child: Text(
                          l10n.calculatorMethodCaption(
                            _method.source,
                            _portionGrams.round(),
                          ),
                          style: t.caption.copyWith(color: c.inkMuted),
                        ),
                      ),
                      const SizedBox(height: InkSpace.s5),
                      _bodyInputs(context),
                      const SizedBox(height: InkSpace.s5),
                      _activityInputs(context),
                      const SizedBox(height: InkSpace.s5),
                      _goalInputs(context, r),
                      const SizedBox(height: InkSpace.s6),
                      _ResultTile(result: r, split: _split),
                      InkSectionHeader(l10n.calculatorMacrosHeader),
                      _MacroEditor(
                        protein: _protein,
                        carb: _carb,
                        fat: _fat,
                        target: r != null && r.hasTarget ? r.target : null,
                        onChanged: (m, v) => setState(() {
                          switch (m) {
                            case Macro.protein:
                              _protein = v;
                            case Macro.carbs:
                              _carb = v;
                            case Macro.fat:
                              _fat = v;
                          }
                        }),
                      ),
                      InkSectionHeader(l10n.calculatorExchangesHeader),
                      _exchangeInputs(context),
                      const SizedBox(height: InkSpace.s4),
                      if (r?.exchanges != null)
                        _ExchangeResult(solution: r!.exchanges!)
                      else
                        Text(
                          r == null
                              ? l10n.calculatorExchangesNeedBody
                              : !r.hasTarget
                              ? l10n.calculatorExchangesNeedTarget
                              : l10n.calculatorExchangesNeedSplit,
                          style: t.body.copyWith(color: c.inkMuted),
                        ),
                      if (r != null) ...[
                        InkSectionHeader(l10n.calculatorCompareHeader),
                        _Compare(chosen: r.estimate, other: r.other),
                        const SizedBox(height: InkSpace.s5),
                        InkButton.secondary(
                          label: _showWorking
                              ? l10n.calculatorHideWorking
                              : l10n.calculatorShowWorking,
                          icon: _showWorking ? InkIcons.minus : InkIcons.plus,
                          expand: true,
                          onPressed: () =>
                              setState(() => _showWorking = !_showWorking),
                        ),
                        if (_showWorking) _Working(result: r),
                      ],
                      const SizedBox(height: InkSpace.s8),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _UseBar(
            result: r,
            blockedReason: notStorable,
            onUse: targets == null || notStorable != null
                ? null
                : () => unawaited(
                    openNewPlan(
                      context,
                      patientId: widget.patient?.id,
                      targets: targets,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _bodyInputs(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final steppers = [
      InkStepper(
        label: l10n.labelAge,
        unit: l10n.calculatorYearsUnit,
        value: _age,
        max: 120,
        compact: true,
        onChanged: (v) => _changeScale(() => _age = v),
      ),
      InkStepper(
        label: l10n.labelHeight,
        unit: l10n.unitCm,
        value: _height,
        max: 260,
        // A measured height may carry a half (164.5): shown, not rounded.
        decimals: 1,
        compact: true,
        onChanged: (v) => setState(() => _height = v),
      ),
      InkStepper(
        label: l10n.labelWeight,
        unit: l10n.unitKg,
        value: _weight,
        // As the measurements accept (patient_measurements.weight_kg).
        max: 500,
        step: 0.5,
        decimals: 1,
        compact: true,
        onChanged: (v) => setState(() => _weight = v),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkSegmented<Sex>(
          semanticLabel: l10n.labelSex,
          segments: [for (final s in Sex.values) (s, s.label(l10n))],
          selected: _sex,
          onChanged: (s) => setState(() => _sex = s),
        ),
        const SizedBox(height: InkSpace.s3),
        LayoutBuilder(
          builder: (context, box) {
            if (box.maxWidth / 3 < 112 || largeText(context)) {
              return Column(
                children: [
                  for (final s in steppers) ...[
                    s,
                    const SizedBox(height: InkSpace.s2),
                  ],
                ],
              );
            }
            return Row(
              children: [
                for (var i = 0; i < steppers.length; i++) ...[
                  if (i > 0) const SizedBox(width: InkSpace.s2),
                  Expanded(child: steppers[i]),
                ],
              ],
            );
          },
        ),
        for (final source in _sources(l10n))
          Padding(
            padding: const EdgeInsetsDirectional.only(top: InkSpace.s2),
            child: Text(
              source,
              style: context.type.caption.copyWith(color: context.ink.inkMuted),
            ),
          ),
        if (_hasBody && _isChild)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: InkSpace.s2),
            child: Text(
              _method == CalcMethod.british
                  ? l10n.calculatorChildBritish
                  : IomEer.covers(_ageYears)
                  ? l10n.calculatorChildIom
                  : l10n.calculatorChildUnder3,
              style: context.type.caption.copyWith(color: context.ink.inkMuted),
            ),
          ),
      ],
    );
  }

  /// Where the weight and height came from, while they are still the
  /// values brought in (a typed change makes them the dietitian's own).
  List<String> _sources(AppLocalizations l10n) {
    final weight = widget.latestWeight;
    final height = widget.latestHeight;
    final record = widget.patient?.heightCm;
    return [
      if (weight != null && _weight == weight.value)
        l10n.calculatorWeightFrom(l10n.dayMonthYear(weight.on)),
      if (height != null && _height == height.value)
        l10n.calculatorHeightFrom(l10n.dayMonthYear(height.on))
      else if (height == null && record != null && _height == record)
        l10n.calculatorHeightFromRecord,
    ];
  }

  Widget _activityInputs(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    if (_usesChildActivity) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.calculatorActivityChildTitle, style: t.captionStrong),
          const SizedBox(height: InkSpace.s2),
          InkScale<ChildActivity>(
            semanticLabel: l10n.calculatorActivityChildSemantic,
            steps: [
              for (final (i, a) in ChildActivity.values.indexed)
                (a, '${i + 1}', a.label(l10n)),
            ],
            selected: _childActivity,
            onChanged: (a) => setState(() => _childActivity = a),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.calculatorActivityTitle, style: t.captionStrong),
        const SizedBox(height: InkSpace.s2),
        InkScale<ActivityLevel>(
          semanticLabel: l10n.calculatorActivityTitle,
          steps: [
            for (final a in ActivityLevel.values)
              (a, '×${a.factor}', a.label(l10n)),
          ],
          selected: _activity,
          onChanged: (a) => setState(() => _activity = a),
          caption: Format.latin(_activity.description(l10n)),
        ),
      ],
    );
  }

  Widget _goalInputs(BuildContext context, _Result? r) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final maintenance = r?.estimate.totalKcal;
    final delta = r == null ? 0.0 : r.target - r.estimate.totalKcal;
    final weekly = NutritionMath.weeklyWeightChangeKg(
      delta,
    ).abs().toStringAsFixed(2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.labelGoal, style: t.captionStrong),
        const SizedBox(height: InkSpace.s2),
        InkScale<CalorieGoal>(
          semanticLabel: l10n.labelGoal,
          steps: [
            for (final g in CalorieGoal.values)
              (
                g,
                g.delta == 0
                    ? '0'
                    : '${g.delta > 0 ? '+' : '−'}${g.delta.abs()}',
                g.label(l10n),
              ),
          ],
          selected: _customTarget == null ? _goal : null,
          onChanged: (g) => setState(() {
            _goal = g;
            _customTarget = null;
          }),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: InkButton.ghost(
            label: _customTarget == null
                ? l10n.calculatorCustomTargetEnter
                : l10n.calculatorCustomTarget,
            icon: InkIcons.edit,
            compact: true,
            onPressed: () => setState(
              () => _customTarget ??= ((maintenance ?? 2000) + _goal.delta)
                  .roundToDouble(),
            ),
          ),
        ),
        if (_customTarget != null) ...[
          const SizedBox(height: InkSpace.s3),
          InkStepper(
            label: l10n.calculatorTargetKcal,
            unit: l10n.unitKcalPerDay,
            value: _customTarget,
            step: 50,
            min: PlanTargets.minKcal.toDouble(),
            max: PlanTargets.maxKcal.toDouble(),
            onChanged: (v) => setState(() => _customTarget = v ?? 0),
          ),
        ],
        if (r != null && delta.abs() >= 1) ...[
          const SizedBox(height: InkSpace.s2),
          Text(
            delta < 0
                ? l10n.calculatorDeficitLine(delta.abs().round(), weekly)
                : l10n.calculatorSurplusLine(delta.abs().round(), weekly),
            style: t.caption.copyWith(color: c.inkMuted),
          ),
        ],
      ],
    );
  }

  Widget _exchangeInputs(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final anchors = [
      (l10n.calculatorAnchorMilk, _milk, (double? v) => _milk = v),
      (
        l10n.calculatorAnchorVegetable,
        _vegetable,
        (double? v) => _vegetable = v,
      ),
      (l10n.calculatorAnchorFruit, _fruit, (double? v) => _fruit = v),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.calculatorAnchorsHint,
          style: t.caption.copyWith(color: c.inkMuted),
        ),
        const SizedBox(height: InkSpace.s3),
        LayoutBuilder(
          builder: (context, box) {
            final steppers = [
              for (final (label, value, set) in anchors)
                InkStepper(
                  label: label,
                  unit: l10n.coreCalcUnitExchange,
                  value: value,
                  step: 0.5,
                  decimals: 1,
                  max: 20,
                  compact: true,
                  onChanged: (v) => setState(() => set(v)),
                ),
            ];
            if (box.maxWidth / 3 < 112 || largeText(context)) {
              return Column(
                children: [
                  for (final s in steppers) ...[
                    s,
                    const SizedBox(height: InkSpace.s2),
                  ],
                ],
              );
            }
            return Row(
              children: [
                for (var i = 0; i < steppers.length; i++) ...[
                  if (i > 0) const SizedBox(width: InkSpace.s2),
                  Expanded(child: steppers[i]),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: InkSpace.s4),
        Text(l10n.calculatorMilkType, style: t.captionStrong),
        const SizedBox(height: InkSpace.s2),
        Wrap(
          spacing: InkSpace.s2,
          runSpacing: InkSpace.s2,
          children: [
            for (final m in MilkFat.values)
              InkChip(
                label: m.label(l10n),
                selected: _milkFat == m,
                onTap: () => setState(() => _milkFat = m),
              ),
          ],
        ),
        const SizedBox(height: InkSpace.s4),
        Text(l10n.calculatorProteinType, style: t.captionStrong),
        const SizedBox(height: InkSpace.s2),
        Wrap(
          spacing: InkSpace.s2,
          runSpacing: InkSpace.s2,
          children: [
            for (final m in MeatFat.values)
              InkChip(
                label: m.label(l10n),
                selected: _meatFat == m,
                onTap: () => setState(() => _meatFat = m),
              ),
          ],
        ),
        const SizedBox(height: InkSpace.s4),
        Text(l10n.calculatorStarchPortionTitle, style: t.captionStrong),
        const SizedBox(height: InkSpace.s2),
        Wrap(
          spacing: InkSpace.s2,
          runSpacing: InkSpace.s2,
          children: [
            InkChip(
              label: l10n.calculatorPortionByMethod(_method.carbPortionGrams),
              selected: _carbPortion == null,
              onTap: () => setState(() => _carbPortion = null),
            ),
            for (final g in const [10.0, 15.0, 20.0, 30.0])
              if (g != _method.carbPortionGrams)
                InkChip(
                  label: l10n.calculatorGrams(g.round()),
                  selected: _carbPortion == g,
                  onTap: () => setState(() => _carbPortion = g),
                ),
          ],
        ),
      ],
    );
  }
}

/// The result on a brand tile: the ring split by macro share of energy,
/// the target in lime at its centre, and the figures behind it.
class _ResultTile extends StatelessWidget {
  const _ResultTile({required this.result, required this.split});

  final _Result? result;
  final MacroSplit split;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final t = context.type;
    final r = result;
    final total = split.total <= 0 ? 1 : split.total;
    final segments = r == null
        ? <RingSegment>[]
        : [
            RingSegment(split.proteinPercent / total, c.protein),
            RingSegment(split.carbPercent / total, c.carbs),
            RingSegment(split.fatPercent / total, c.fat),
          ];
    // With large text the figure in the ring is twice as big: the ring
    // takes the tile's whole width and its caption moves under it.
    final big = largeText(context);
    final ringSize = (MediaQuery.sizeOf(context).width * (big ? 1 : 0.62))
        .clamp(200.0, big ? 360.0 : 280.0);
    final caption = Text(
      r == null ? l10n.calculatorEnterBody : l10n.unitKcalPerDay,
      textAlign: TextAlign.center,
      style: t.caption.copyWith(color: c.onBrandMuted),
    );
    final figures = r == null
        ? const <(String, String)>[]
        : [
            (
              l10n.calculatorFigureMaintenance,
              '${r.estimate.totalKcal.round()}',
            ),
            if (r.estimate.restingKcal != null)
              (
                r.estimate.restingLabel ?? l10n.calculatorFigureResting,
                '${r.estimate.restingKcal!.round()}',
              ),
            ('BMI', _isAdultBmi(r) ? r.bmiStep.result : '${r.bmiStep.result}*'),
          ];

    return InkTile(
      tone: InkTileTone.brand,
      padding: const EdgeInsetsDirectional.fromSTEB(
        InkSpace.s5,
        InkSpace.s6,
        InkSpace.s5,
        InkSpace.s5,
      ),
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, box) => LiveRing(
              segments: segments,
              track: c.onBrand.withValues(alpha: 0.14),
              stroke: 18,
              size: math.min(ringSize, box.maxWidth),
              semanticLabel: r == null
                  ? l10n.calculatorRingEmptySemantic
                  : l10n.calculatorRingSemantic(
                      r.target.round(),
                      Format.num(split.proteinPercent),
                      Format.num(split.carbPercent),
                      Format.num(split.fatPercent),
                    ),
              child: ExcludeSemantics(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (r == null)
                      Text('—', style: t.hero.copyWith(color: c.onBrandMuted))
                    else
                      CountUp(
                        value: r.target,
                        style: t.hero.copyWith(color: c.onBrandAccent),
                      ),
                    if (!big) caption,
                  ],
                ),
              ),
            ),
          ),
          if (big) ...[const SizedBox(height: InkSpace.s2), caption],
          if (r != null) ...[
            const SizedBox(height: InkSpace.s5),
            Row(
              children: [
                for (final (label, value) in figures)
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          value,
                          textDirection: TextDirection.ltr,
                          style: t.number.copyWith(color: c.onBrand),
                        ),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          style: t.caption.copyWith(color: c.onBrandMuted),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: InkSpace.s3),
            Text(
              _isAdultBmi(r)
                  ? NutritionMath.bmiBand(r.bmi).label(l10n)
                  : l10n.calculatorChildBmiNote,
              textAlign: TextAlign.center,
              style: t.captionStrong.copyWith(color: c.onBrand),
            ),
          ],
        ],
      ),
    );
  }

  static bool _isAdultBmi(_Result r) => !r.estimate.isPediatric;
}

/// Three macro rows: colour, editable percentage, grams, and a bar in the
/// macro's colour showing its share. The total must be 100; anything else
/// is said in Danger with the number.
class _MacroEditor extends StatelessWidget {
  const _MacroEditor({
    required this.protein,
    required this.carb,
    required this.fat,
    required this.target,
    required this.onChanged,
  });

  final double protein;
  final double carb;
  final double fat;
  final double? target;
  final void Function(Macro, double) onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final t = context.type;
    final total = protein + carb + fat;
    final valid = (total - 100).abs() < 0.01;
    final values = {Macro.protein: protein, Macro.carbs: carb, Macro.fat: fat};
    final perGram = {
      Macro.protein: NutritionMath.proteinKcalPerGram,
      Macro.carbs: NutritionMath.carbKcalPerGram,
      Macro.fat: NutritionMath.fatKcalPerGram,
    };
    int grams(Macro m) => (target! * values[m]! / 100 / perGram[m]!).round();
    return InkTile(
      padding: const EdgeInsetsDirectional.all(InkSpace.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final m in Macro.values) ...[
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: InkSpace.s1,
              children: [
                // The grams go under the name when both do not fit.
                Wrap(
                  spacing: InkSpace.s3,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: m.fill(c),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: InkSpace.s2),
                        Flexible(
                          child: Text(m.label(l10n), style: t.bodyStrong),
                        ),
                      ],
                    ),
                    if (target != null)
                      Text(
                        l10n.calculatorGrams(grams(m)),
                        style: t.number.copyWith(color: m.text(c)),
                      ),
                  ],
                ),
                _PercentNudger(
                  label: m.label(l10n),
                  value: values[m]!,
                  onChanged: (v) => onChanged(m, v),
                ),
              ],
            ),
            const SizedBox(height: InkSpace.s2),
            MeterBar(
              value: values[m]!,
              target: 100,
              color: m.fill(c),
              height: 10,
            ),
            const SizedBox(height: InkSpace.s4),
          ],
          Semantics(
            liveRegion: true,
            child: Row(
              children: [
                InkIcon(
                  valid ? InkIcons.check : InkIcons.error,
                  size: InkSpace.iconSmall,
                  color: valid ? c.ink : c.dangerText,
                ),
                const SizedBox(width: InkSpace.s2),
                Expanded(
                  child: Text(
                    valid
                        ? l10n.calculatorSplitTotalOk
                        : l10n.calculatorSplitTotalBad(Format.num(total)),
                    style: t.captionStrong.copyWith(
                      color: valid ? c.inkMuted : c.dangerText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// − 30% + : steps of 5, typed values allowed.
class _PercentNudger extends StatelessWidget {
  const _PercentNudger({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkIconButton(
          icon: InkIcons.minus,
          tooltip: l10n.calculatorDecrease(label),
          filled: true,
          size: 36,
          onPressed: value <= 0
              ? null
              : () => onChanged((value - 5).clamp(0, 100)),
        ),
        SizedBox(
          width: 52,
          child: Text(
            '${Format.num(value)}%',
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: t.number,
          ),
        ),
        InkIconButton(
          icon: InkIcons.plus,
          tooltip: l10n.calculatorIncrease(label),
          filled: true,
          size: 36,
          onPressed: value >= 100
              ? null
              : () => onChanged((value + 5).clamp(0, 100)),
        ),
      ],
    );
  }
}

class _ExchangeResult extends StatelessWidget {
  const _ExchangeResult({required this.solution});

  final ExchangeSolution solution;

  @override
  Widget build(BuildContext context) {
    final c = context.ink;
    final t = context.type;
    final l10n = AppLocalizations.of(context);
    final d = solution.delta;
    bool over(ExchangeGroup g) => solution.overshot.contains(g);
    String state(ExchangeGroup g) => g.isAnchor
        ? l10n.calculatorExchangeSet
        : l10n.calculatorExchangeComputed;
    String signed(double v) =>
        Format.ltr('${v >= 0 ? '+' : '−'}${v.abs().round()}');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final cols = box.maxWidth >= 520 && !largeText(context) ? 6 : 3;
            final w = (box.maxWidth - InkSpace.s2 * (cols - 1)) / cols;
            return Wrap(
              spacing: InkSpace.s2,
              runSpacing: InkSpace.s2,
              children: [
                for (final g in ExchangeGroup.values)
                  SizedBox(
                    width: w,
                    child: Semantics(
                      label: over(g)
                          ? l10n.calculatorExchangeTileSemanticOver(
                              g.label(l10n),
                              Format.num(solution.countOf(g)),
                              state(g),
                            )
                          : l10n.calculatorExchangeTileSemantic(
                              g.label(l10n),
                              Format.num(solution.countOf(g)),
                              state(g),
                            ),
                      excludeSemantics: true,
                      child: InkTile.card(
                        tone: g.isAnchor
                            ? InkTileTone.sunken
                            : InkTileTone.surface,
                        padding: const EdgeInsetsDirectional.all(InkSpace.s3),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InkIcon(
                              groupIcon(g),
                              size: InkSpace.iconSmall,
                              color: groupColor(g, c),
                            ),
                            const SizedBox(height: InkSpace.s2),
                            Text(
                              Format.num(solution.countOf(g)),
                              textDirection: TextDirection.ltr,
                              style: t.number.copyWith(
                                color: solution.overshot.contains(g)
                                    ? c.dangerText
                                    : c.ink,
                              ),
                            ),
                            Text(g.label(l10n), style: t.caption),
                            Text(
                              state(g),
                              style: t.caption.copyWith(color: c.inkMuted),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: InkSpace.s3),
        Text(
          l10n.calculatorAchievedLine(
            solution.achieved.carb.round(),
            signed(d.carb),
            solution.achieved.protein.round(),
            signed(d.protein),
            solution.achieved.fat.round(),
            signed(d.fat),
          ),
          style: t.caption.copyWith(color: c.inkMuted),
        ),
        Text(
          l10n.calculatorCarbPortions(
            solution.carbPortions.toStringAsFixed(1),
            CalcStep.n(solution.carbPortionGrams),
          ),
          style: t.caption.copyWith(color: c.inkMuted),
        ),
        if (solution.overshot.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: InkSpace.s2),
            child: Text(
              l10n.calculatorOvershot(
                solution.overshot
                    .map((g) => g.label(l10n))
                    .join(l10n.calculatorAndSeparator),
              ),
              style: t.captionStrong.copyWith(color: c.dangerText),
            ),
          ),
      ],
    );
  }
}

class _Compare extends StatelessWidget {
  const _Compare({required this.chosen, required this.other});

  final EnergyEstimate chosen;
  final EnergyEstimate other;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    final delta = other.totalKcal - chosen.totalKcal;
    return InkGroup(
      children: [
        for (final (e, on) in [(chosen, true), (other, false)])
          InkRow(
            title: e.method.label(l10n),
            subtitle: Format.latin(e.basis),
            titleStyle: on ? t.bodyStrong : t.body,
            trailing: Text(
              '${e.totalKcal.round()}',
              textDirection: TextDirection.ltr,
              style: t.number.copyWith(color: on ? c.ink : c.inkMuted),
            ),
          ),
        Padding(
          padding: const EdgeInsetsDirectional.all(InkSpace.s4),
          child: Text(
            delta.abs() < 25
                ? l10n.calculatorMethodsClose(delta.abs().round())
                : l10n.calculatorMethodsApart(delta.abs().round()),
            style: t.caption.copyWith(color: c.inkMuted),
          ),
        ),
      ],
    );
  }
}

/// Every step as the code performed it.
class _Working extends StatelessWidget {
  const _Working({required this.result});
  final _Result result;

  @override
  Widget build(BuildContext context) {
    final steps = [
      result.bmiStep,
      ...result.estimate.steps,
      ...?result.macro?.$2,
      ...?result.exchanges?.steps,
    ];
    final l10n = AppLocalizations.of(context);
    final t = context.type;
    final c = context.ink;
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: InkSpace.s4),
      child: InkGroup(
        children: [
          for (final s in steps)
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: InkSpace.s4,
                vertical: InkSpace.s3,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(Format.latin(s.label), style: t.captionStrong),
                  Text(
                    Format.latin(
                      '${s.expression} = ${s.result}'
                      '${s.unit == null ? '' : ' ${s.unit}'}',
                    ),
                    textDirection: TextDirection.ltr,
                    style: t.numberSmall,
                  ),
                  if (s.note != null)
                    Text(
                      Format.latin(s.note!),
                      style: t.caption.copyWith(color: c.inkMuted),
                    ),
                  if (s.source != null)
                    Text(
                      l10n.calculatorSource(s.source!),
                      style: t.caption.copyWith(color: c.inkMuted),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Pinned at the bottom, always in view (also with the keyboard up): the
/// target as the hero number in lime, the three macros in their colours,
/// and "Use in a plan". Solid ink, not frosted: the blur is reserved for
/// the nav and the plan builder's bar.
class _UseBar extends StatelessWidget {
  const _UseBar({
    required this.result,
    required this.onUse,
    required this.blockedReason,
  });

  final _Result? result;
  final VoidCallback? onUse;

  /// Why "Use in a plan" is off although there is a result.
  final String? blockedReason;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = context.ink;
    final t = context.type;
    final g = result?.macro?.$1;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.inverse,
        borderRadius: InkSpace.sheetRadius,
      ),
      child: SafeArea(
        top: false,
        child: InkWidth(
          child: Padding(
            padding: const EdgeInsetsDirectional.only(
              top: InkSpace.s4,
              bottom: InkSpace.s3,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: InkSpace.s4,
                  runSpacing: InkSpace.s2,
                  children: [
                    // The unit follows the figure, or goes under it when
                    // both do not fit (large text on a small phone).
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.end,
                      spacing: InkSpace.s2,
                      children: [
                        if (result == null)
                          Text(
                            '—',
                            style: t.hero.copyWith(color: c.onInverseMuted),
                          )
                        else
                          CountUp(
                            value: result!.target,
                            style: t.hero.copyWith(color: c.accent),
                            semanticsSuffix: ' ${l10n.unitKcalPerDay}',
                          ),
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            bottom: InkSpace.s2,
                          ),
                          child: Text(
                            l10n.unitKcalPerDay,
                            style: t.caption.copyWith(color: c.onInverseMuted),
                          ),
                        ),
                      ],
                    ),
                    if (g != null)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          bottom: InkSpace.s1,
                        ),
                        child: Wrap(
                          spacing: InkSpace.s3,
                          children: [
                            for (final (m, grams) in [
                              (Macro.protein, g.protein),
                              (Macro.carbs, g.carb),
                              (Macro.fat, g.fat),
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
                                  const SizedBox(width: InkSpace.s1),
                                  Text(
                                    l10n.calculatorMacroGramsCompact(
                                      m.label(l10n),
                                      grams.round(),
                                    ),
                                    style: t.captionStrong.copyWith(
                                      color: c.onInverse,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: InkSpace.s3),
                if (blockedReason case final why?) ...[
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      why,
                      style: t.captionStrong.copyWith(color: c.onInverse),
                    ),
                  ),
                  const SizedBox(height: InkSpace.s2),
                ],
                InkButton(
                  label: l10n.calculatorUseInPlan,
                  // Drawn pointing right (forward in LTR); mirrors to
                  // point left, forward in Arabic.
                  icon: InkIcons.arrowRight,
                  kind: InkButtonKind.accent,
                  expand: true,
                  onPressed: onUse,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
