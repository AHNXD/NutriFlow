import 'package:flutter/material.dart';

import '../../models/calc_step.dart';
import '../../models/energy_equations.dart';
import '../../models/exchange_math.dart';
import '../../models/nutrition_math.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../ui/buttons.dart';
import '../../ui/content_width.dart';
import '../../ui/fields.dart';
import '../../ui/page.dart';
import '../../ui/panel.dart';
import '../../ui/states.dart';
import '../../widgets/calc_steps_panel.dart';

/// Energy, macro and exchange calculator. Reads nothing and writes nothing
/// — it is a bedside tool, so there is no plan to attach to and nothing to
/// save.
///
/// Page pattern: report runner — the inputs and their results on one page.
/// Phones and tablet portrait read in one column with the headline result
/// pinned at the bottom; tablet landscape puts the results in a pane of
/// their own beside the inputs.
class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  final _age = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();

  Sex _sex = Sex.female;
  ActivityLevel _activity = ActivityLevel.moderate;

  /// Only used on the American paediatric path, where the activity term
  /// lives inside the EER equation instead of multiplying a BMR.
  ChildActivity _childActivity = ChildActivity.lowActive;

  /// Which published convention the numbers follow. American is the
  /// default because it is what the app shipped with — switching it would
  /// silently restate every plan already written against Mifflin.
  CalcMethod _method = CalcMethod.american;

  /// Calories the macros are divided over. TDEE is only maintenance — a
  /// plan is almost always written against a deficit or a surplus, so the
  /// split has to come off this number, not off TDEE.
  final _target = TextEditingController();

  /// While false the target tracks maintenance, so changing weight or
  /// activity keeps it meaningful. Typing in the field pins it.
  bool _targetPinned = false;

  // A common clinical starting split; the dietitian edits it per patient.
  final _protein = TextEditingController(text: '30');
  final _carb = TextEditingController(text: '40');
  final _fat = TextEditingController(text: '30');

  // Exchange anchors. The dietitian sets these three; starch, protein and
  // fat are then solved from what they leave. The defaults are the
  // baseline the exchange literature starts from.
  final _milk = TextEditingController(text: '2');
  final _vegetable = TextEditingController(text: '3');
  final _fruit = TextEditingController(text: '3');

  MilkFat _milkFat = MilkFat.skim;
  MeatFat _meatFat = MeatFat.lean;

  /// Grams of carbohydrate in one starch portion. Empty means "follow the
  /// method" (15 g US list, 10 g UK portion); some dietitians work in 30 g
  /// portions and count 30/60/90/120, so this is an override rather than a
  /// fourth hardcoded convention.
  final _carbPortion = TextEditingController();

  /// Which step panels are open. Held here, not inside each panel, so one
  /// action can open or close all of them.
  final _openPanels = <String>{};

  static const _panelIds = {'energy', 'macros', 'exchanges'};

  /// The results block in the one-column layout, captured as it builds, so
  /// the pinned result bar can scroll to it.
  BuildContext? _resultsContext;

  @override
  void dispose() {
    for (final c in [
      _age,
      _height,
      _weight,
      _target,
      _protein,
      _carb,
      _fat,
      _milk,
      _vegetable,
      _fruit,
      _carbPortion,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  double? get _weightKg => double.tryParse(_weight.text.trim());
  double? get _heightCm => double.tryParse(_height.text.trim());
  int? get _ageYears => int.tryParse(_age.text.trim());

  bool get _hasBody =>
      (_weightKg ?? 0) > 0 && (_heightCm ?? 0) > 0 && (_ageYears ?? 0) > 0;

  bool get _isChild =>
      _ageYears != null && _ageYears! < EnergyCalculator.adultFromAge;

  /// True when the activity input should be the IOM PA coefficient rather
  /// than a PAL multiplier — i.e. the American path for a child the EER
  /// equations actually cover.
  bool get _usesChildActivity =>
      _method == CalcMethod.american && _isChild && IomEer.covers(_ageYears!);

  /// The calorie figure the macros divide. Falls back to maintenance until
  /// the dietitian types their own.
  double _targetKcal(double maintenance) {
    if (!_targetPinned) return maintenance;
    final typed = double.tryParse(_target.text.trim());
    return (typed != null && typed > 0) ? typed : maintenance;
  }

  MacroSplit get _split => MacroSplit(
    proteinPercent: double.tryParse(_protein.text.trim()) ?? 0,
    carbPercent: double.tryParse(_carb.text.trim()) ?? 0,
    fatPercent: double.tryParse(_fat.text.trim()) ?? 0,
  );

  double _anchor(TextEditingController c) =>
      double.tryParse(c.text.trim()) ?? 0;

  /// The starch portion unit actually in force.
  double get _carbPortionGrams {
    final typed = double.tryParse(_carbPortion.text.trim());
    if (typed != null && typed > 0) return typed;
    return _method.carbPortionGrams.toDouble();
  }

  bool get _portionOverridden =>
      (double.tryParse(_carbPortion.text.trim()) ?? 0) > 0;

  /// Every input rebuilds the page, as the old form's `onChanged` did.
  void _changed([Object? _]) => setState(() {});

  void _togglePanel(String id) => setState(() {
    if (!_openPanels.remove(id)) _openPanels.add(id);
  });

  void _toggleAllPanels() => setState(() {
    if (_openPanels.isEmpty) {
      _openPanels.addAll(_panelIds);
    } else {
      _openPanels.clear();
    }
  });

  void _showResults() {
    final target = _resultsContext;
    if (target == null || !target.mounted) return;
    Scrollable.ensureVisible(
      target,
      duration: resolveMotion(context, context.motion.long),
      curve: context.motion.standard,
    );
  }

  @override
  Widget build(BuildContext context) {
    final results = _hasBody ? _compute() : null;
    final split = _split;
    final kcal = results == null
        ? 0.0
        : _targetKcal(results.estimate.totalKcal);

    // Grams and their working come back together, so the panel can never
    // show a split that is not the one the exchanges were solved from.
    final macro = (results != null && split.isValid)
        ? MacroGrams.fromSplit(kcal: kcal, split: split)
        : null;

    final exchanges = macro == null
        ? null
        : ExchangeSolver.solve(
            target: macro.$1,
            milkExchanges: _anchor(_milk),
            vegetableExchanges: _anchor(_vegetable),
            fruitExchanges: _anchor(_fruit),
            milkFat: _milkFat,
            meatFat: _meatFat,
            carbPortionGrams: _carbPortionGrams,
          );

    final allOpen = _openPanels.isNotEmpty;
    final header = PageHeader(
      title: 'الآلة الحاسبة الغذائية',
      actions: [
        AppIconButton(
          icon: allOpen ? Icons.unfold_less : Icons.unfold_more,
          tooltip: allOpen ? 'إخفاء كل التفاصيل' : 'إظهار تفاصيل كل الحسابات',
          selected: allOpen,
          onPressed: _toggleAllPanels,
        ),
      ],
    );

    final inputs = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _MethodSection(
          method: _method,
          onChanged: (m) => setState(() => _method = m),
        ),
        _PatientSection(
          sex: _sex,
          onSex: (s) => setState(() => _sex = s),
          age: _age,
          height: _height,
          weight: _weight,
          onChanged: _changed,
          method: _method,
          childAge: _isChild ? _ageYears : null,
        ),
        _ActivitySection(
          usesChildActivity: _usesChildActivity,
          activity: _activity,
          childActivity: _childActivity,
          sex: _sex,
          onActivity: (v) => setState(() => _activity = v),
          onChildActivity: (v) => setState(() => _childActivity = v),
        ),
        if (results != null)
          _TargetSection(
            controller: _target,
            maintenance: results.estimate.totalKcal,
            target: kcal,
            pinned: _targetPinned,
            onGoal: (goal) => setState(() {
              _targetPinned = true;
              _target.text = (results.estimate.totalKcal + goal.delta)
                  .round()
                  .toString();
            }),
            onTyped: () => setState(() => _targetPinned = true),
            onReset: () => setState(() {
              _targetPinned = false;
              _target.clear();
            }),
          ),
        _MacroSection(
          protein: _protein,
          carb: _carb,
          fat: _fat,
          split: split,
          onChanged: _changed,
        ),
        _ExchangeInputSection(
          milk: _milk,
          vegetable: _vegetable,
          fruit: _fruit,
          onChanged: _changed,
          milkFat: _milkFat,
          meatFat: _meatFat,
          onMilkFat: (v) => setState(() => _milkFat = v),
          onMeatFat: (v) => setState(() => _meatFat = v),
          carbPortion: _carbPortion,
          methodGrams: _method.carbPortionGrams,
          effectiveGrams: _carbPortionGrams,
          overridden: _portionOverridden,
          onPreset: (g) => setState(() {
            _carbPortion.text = g.toString();
          }),
          onClearPortion: () => setState(_carbPortion.clear),
        ),
      ],
    );

    final resultsView = results == null
        ? const _EmptyResults()
        : _Results(
            results: results,
            split: split,
            activity: _activity,
            usesChildActivity: _usesChildActivity,
            targetKcal: kcal,
            exchanges: exchanges,
            macroSteps: macro?.$2 ?? const [],
            openPanels: _openPanels,
            onTogglePanel: _togglePanel,
          );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (WindowSize.forWidth(constraints.maxWidth).canShowTwoPanes) {
          _resultsContext = null;
          return _TwoPaneLayout(
            header: header,
            inputs: inputs,
            results: resultsView,
          );
        }
        return AppPage(
          size: ContentSize.form,
          header: header,
          slivers: [
            SliverToBoxAdapter(child: inputs),
            SliverToBoxAdapter(
              child: Builder(
                builder: (resultsContext) {
                  _resultsContext = resultsContext;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionHeader(title: 'النتائج'),
                      resultsView,
                    ],
                  );
                },
              ),
            ),
          ],
          footer: _ResultBar(
            kcal: results == null ? null : kcal,
            isAdjusted:
                results != null &&
                (kcal - results.estimate.totalKcal).abs() >= 1,
            grams: macro == null
                ? null
                : (
                    protein: split.proteinGrams(kcal),
                    carb: split.carbGrams(kcal),
                    fat: split.fatGrams(kcal),
                  ),
            onTap: _showResults,
          ),
        );
      },
    );
  }

  _Computed _compute() {
    final bmi = NutritionMath.bmi(weightKg: _weightKg!, heightCm: _heightCm!);
    EnergyEstimate run(CalcMethod method) => EnergyCalculator.estimate(
      method: method,
      sex: _sex,
      weightKg: _weightKg!,
      heightCm: _heightCm!,
      ageYears: _ageYears!,
      activity: _activity,
      childActivity: _childActivity,
    );

    return _Computed(
      bmi: bmi,
      bmiStep: EnergyCalculator.bmiStep(
        weightKg: _weightKg!,
        heightCm: _heightCm!,
      ),
      band: NutritionMath.bmiBand(bmi),
      estimate: run(_method),
      // The dietitian picks one method, but seeing what the other one says
      // costs nothing and is the whole point of supporting both.
      comparison: run(_method.other),
      isChild: _isChild,
    );
  }
}

class _Computed {
  const _Computed({
    required this.bmi,
    required this.bmiStep,
    required this.band,
    required this.estimate,
    required this.comparison,
    required this.isChild,
  });

  final double bmi;
  final CalcStep bmiStep;
  final BmiBand band;
  final EnergyEstimate estimate;
  final EnergyEstimate comparison;
  final bool isChild;
}

typedef _Grams = ({double protein, double carb, double fat});

/// Tablet landscape and wider: the header across the top, the inputs on the
/// start side and the results in their own scrolling pane.
class _TwoPaneLayout extends StatelessWidget {
  const _TwoPaneLayout({
    required this.header,
    required this.inputs,
    required this.results,
  });

  final Widget header;
  final Widget inputs;
  final Widget results;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ContentWidth(size: ContentSize.full, child: header),
            const Divider(height: 1),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 3,
                    child: SingleChildScrollView(
                      child: ContentWidth(
                        size: ContentSize.form,
                        top: m.s4,
                        bottom: m.s12,
                        child: inputs,
                      ),
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    flex: 2,
                    child: ColoredBox(
                      color: p.surface,
                      child: SingleChildScrollView(
                        child: ContentWidth(
                          size: ContentSize.full,
                          top: m.s4,
                          bottom: m.s12,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SectionHeader(title: 'النتائج', top: 0),
                              results,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The headline result pinned under the one-column layout: the calorie
/// target and the three macros in grams. Tapping it scrolls to the full
/// results. Before the body measurements are in, it says what to enter.
class _ResultBar extends StatelessWidget {
  const _ResultBar({
    required this.kcal,
    required this.isAdjusted,
    required this.grams,
    required this.onTap,
  });

  /// Null until age, height and weight are entered.
  final double? kcal;
  final bool isAdjusted;

  /// Null while the split does not add up to 100%.
  final _Grams? grams;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final kcal = this.kcal;
    final grams = this.grams;
    final label = isAdjusted ? 'السعرات المستهدفة' : 'سعرات الثبات';

    final Widget content;
    if (kcal == null) {
      content = ConstrainedBox(
        constraints: BoxConstraints(minHeight: m.hitTarget),
        child: Row(
          children: [
            Icon(Icons.info_outline, size: m.iconMedium, color: p.inkMuted),
            SizedBox(width: m.s2),
            Expanded(
              child: Text(
                'أدخل العمر والطول والوزن لعرض النتائج',
                style: context.text.bodyMedium?.copyWith(color: p.inkMuted),
              ),
            ),
          ],
        ),
      );
    } else {
      content = Semantics(
        button: true,
        label:
            '$label ${kcal.round()} سعرة'
            '${grams == null ? '' : '، بروتين ${grams.protein.round()} غ، كارب ${grams.carb.round()} غ، دهون ${grams.fat.round()} غ'}'
            '. عرض النتائج كاملة',
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: m.controlRadius,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: m.hitTarget),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(label, style: context.text.bodySmall),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '${kcal.round()}',
                            style: context.numbers.figureLarge,
                          ),
                          SizedBox(width: m.s1),
                          Text('سعرة', style: context.text.bodySmall),
                        ],
                      ),
                    ],
                  ),
                ),
                if (grams == null)
                  Flexible(
                    flex: 2,
                    child: Text(
                      'صحّح النسب ليصبح مجموعها ١٠٠٪',
                      style: context.text.bodyMedium?.copyWith(color: p.danger),
                    ),
                  )
                else ...[
                  _BarFigure(label: 'بروتين', grams: grams.protein),
                  _BarFigure(label: 'كارب', grams: grams.carb),
                  _BarFigure(label: 'دهون', grams: grams.fat),
                ],
                SizedBox(width: m.s2),
                Icon(Icons.expand_more, size: m.iconMedium, color: p.inkMuted),
              ],
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(
          top: BorderSide(color: p.hairline, width: m.hairlineWidth),
        ),
      ),
      child: SafeArea(
        top: false,
        child: ContentWidth(
          size: ContentSize.form,
          top: m.s2,
          bottom: m.s2,
          child: content,
        ),
      ),
    );
  }
}

class _BarFigure extends StatelessWidget {
  const _BarFigure({required this.label, required this.grams});

  final String label;
  final double grams;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.only(start: context.metrics.s4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: context.text.bodySmall),
          Text('${grams.round()} غ', style: context.numbers.figure),
        ],
      ),
    );
  }
}

/// One muted line under a section header that says what the section
/// decides.
class _SectionIntro extends StatelessWidget {
  const _SectionIntro(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.only(bottom: context.metrics.s3),
      child: Text(
        text,
        style: context.text.bodyMedium?.copyWith(
          color: context.palette.inkMuted,
        ),
      ),
    );
  }
}

enum _Tone { neutral, accent, success, warning, danger }

/// A tinted note: a consequence of the inputs (a deficit, a disagreement
/// between methods, an overshoot) set apart from the numbers themselves.
class _Note extends StatelessWidget {
  const _Note({required this.text, this.icon, this.title, this.tone});

  final String text;
  final String? title;
  final IconData? icon;
  final _Tone? tone;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final (fill, mark) = switch (tone ?? _Tone.neutral) {
      _Tone.neutral => (p.sunken, p.inkMuted),
      _Tone.accent => (p.accentWeak, p.accent),
      _Tone.success => (p.successWeak, p.success),
      _Tone.warning => (p.warningWeak, p.warning),
      _Tone.danger => (p.dangerWeak, p.danger),
    };
    return DecoratedBox(
      decoration: BoxDecoration(color: fill, borderRadius: m.controlRadius),
      child: Padding(
        padding: EdgeInsetsDirectional.symmetric(
          horizontal: m.s3,
          vertical: m.s2,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null) ...[
              Padding(
                padding: EdgeInsetsDirectional.only(top: m.s1 / 2),
                child: Icon(icon, size: m.iconMedium, color: mark),
              ),
              SizedBox(width: m.s2),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null)
                    Text(title!, style: context.text.labelMedium),
                  Text(text, style: context.text.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Picks the convention the whole screen computes under.
class _MethodSection extends StatelessWidget {
  const _MethodSection({required this.method, required this.onChanged});

  final CalcMethod method;
  final ValueChanged<CalcMethod> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'طريقة الحساب', top: 0),
        const _SectionIntro('تحدد معادلة الطاقة ووحدة حساب الكارب'),
        AppSegmented<CalcMethod>(
          expand: true,
          segments: [for (final v in CalcMethod.values) (v, v.labelAr)],
          selected: method,
          onChanged: onChanged,
        ),
        SizedBox(height: m.s2),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsetsDirectional.only(top: m.s1 / 2),
              child: Icon(
                Icons.science_outlined,
                size: m.iconSmall,
                color: p.inkMuted,
              ),
            ),
            SizedBox(width: m.s2),
            Expanded(
              child: Text(
                '${method.sourceAr} — حصة الكارب '
                '${method.carbPortionGrams} غ',
                style: context.text.bodySmall,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Sex, age, height and weight — the three numbers every result needs.
class _PatientSection extends StatelessWidget {
  const _PatientSection({
    required this.sex,
    required this.onSex,
    required this.age,
    required this.height,
    required this.weight,
    required this.onChanged,
    required this.method,
    required this.childAge,
  });

  final Sex sex;
  final ValueChanged<Sex> onSex;
  final TextEditingController age;
  final TextEditingController height;
  final TextEditingController weight;
  final ValueChanged<double?> onChanged;
  final CalcMethod method;

  /// Set when the age is under the adult equations' range.
  final int? childAge;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'بيانات المريض/ة'),
        AppSegmented<Sex>(
          expand: true,
          segments: [for (final s in Sex.values) (s, s.labelAr)],
          selected: sex,
          onChanged: onSex,
        ),
        SizedBox(height: m.s4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: NumberField(
                label: 'العمر',
                controller: age,
                unit: 'سنة',
                min: 0,
                max: 120,
                decimals: 0,
                showOptional: false,
                onChanged: onChanged,
              ),
            ),
            SizedBox(width: m.s3),
            Expanded(
              child: NumberField(
                label: 'الطول',
                controller: height,
                unit: 'سم',
                min: 40,
                max: 250,
                showOptional: false,
                onChanged: onChanged,
              ),
            ),
            SizedBox(width: m.s3),
            Expanded(
              child: NumberField(
                label: 'الوزن',
                controller: weight,
                unit: 'كغ',
                min: 2,
                max: 350,
                showOptional: false,
                onChanged: onChanged,
              ),
            ),
          ],
        ),
        if (childAge != null) ...[
          SizedBox(height: m.s3),
          _PediatricNote(method: method, ageYears: childAge!),
        ],
      ],
    );
  }
}

/// Explains which equation a child is being costed with, because the
/// equation changes at 3 and at 19 and the difference is not cosmetic.
class _PediatricNote extends StatelessWidget {
  const _PediatricNote({required this.method, required this.ageYears});

  final CalcMethod method;
  final int ageYears;

  @override
  Widget build(BuildContext context) {
    final (text, icon) = switch (method) {
      CalcMethod.british => (
        'طفل/ة — معادلة Henry بالنطاق العمري المناسب. الجنس وحده لا يكفي: '
            'لكل نطاق عمري معاملات مختلفة.',
        Icons.child_care_outlined,
      ),
      CalcMethod.american when IomEer.covers(ageYears) => (
        'طفل/ة — معادلة IOM EER، وهي تعطي الطاقة الكلية مباشرة '
            '(تشمل النشاط وطاقة النمو)، فلا يُضرب عليها عامل نشاط.',
        Icons.child_care_outlined,
      ),
      CalcMethod.american => (
        'تحت ٣ سنوات: لا توجد معادلة أمريكية بالوزن والطول، '
            'فتُستخدم Henry بدلًا من مدّ Mifflin خارج نطاقها.',
        Icons.info_outline,
      ),
    };
    return _Note(text: text, icon: icon, tone: _Tone.accent);
  }
}

/// Activity input. Which ladder is shown depends on the method, because the
/// American child equation takes a PA coefficient inside the formula while
/// every other path multiplies a BMR by a PAL.
class _ActivitySection extends StatelessWidget {
  const _ActivitySection({
    required this.usesChildActivity,
    required this.activity,
    required this.childActivity,
    required this.sex,
    required this.onActivity,
    required this.onChildActivity,
  });

  final bool usesChildActivity;
  final ActivityLevel activity;
  final ChildActivity childActivity;
  final Sex sex;
  final ValueChanged<ActivityLevel> onActivity;
  final ValueChanged<ChildActivity> onChildActivity;

  @override
  Widget build(BuildContext context) {
    if (usesChildActivity) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(title: 'مستوى النشاط (معامل PA)'),
          const _SectionIntro(
            'معامل داخل معادلة EER، ويختلف بين الأولاد والبنات',
          ),
          RadioGroup<ChildActivity>(
            groupValue: childActivity,
            onChanged: (v) => onChildActivity(v ?? childActivity),
            child: Panel(
              children: [
                for (final level in ChildActivity.values)
                  RadioRow<ChildActivity>(
                    value: level,
                    label: level.labelAr,
                    subtitle: '×${level.coefficient(sex)}',
                  ),
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'مستوى النشاط'),
        RadioGroup<ActivityLevel>(
          groupValue: activity,
          onChanged: (v) => onActivity(v ?? activity),
          child: Panel(
            children: [
              for (final level in ActivityLevel.values)
                RadioRow<ActivityLevel>(
                  value: level,
                  label: level.labelAr,
                  subtitle: '${level.descriptionAr} · ×${level.factor}',
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Maintenance -> goal -> target. Shows the gap from maintenance and what
/// that gap works out to per week, so a deficit is chosen with its
/// consequence visible rather than as a bare number.
class _TargetSection extends StatelessWidget {
  const _TargetSection({
    required this.controller,
    required this.maintenance,
    required this.target,
    required this.pinned,
    required this.onGoal,
    required this.onTyped,
    required this.onReset,
  });

  final TextEditingController controller;
  final double maintenance;
  final double target;
  final bool pinned;
  final ValueChanged<CalorieGoal> onGoal;
  final VoidCallback onTyped;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final delta = target - maintenance;
    final weekly = NutritionMath.weeklyWeightChangeKg(delta);

    // A goal reads as chosen while the target is exactly what it sets.
    CalorieGoal? current;
    for (final goal in CalorieGoal.values) {
      if ((maintenance + goal.delta).round() == target.round()) current = goal;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'السعرات المستهدفة'),
        _SectionIntro(
          'الماكروز تُوزَّع على هذا الرقم. سعرات الثبات '
          '${maintenance.round()}.',
        ),
        ChoiceChipRow<CalorieGoal?>(
          options: [
            for (final goal in CalorieGoal.values)
              (
                goal,
                goal.delta == 0
                    ? goal.labelAr
                    : '${goal.labelAr} (${goal.delta > 0 ? '+' : '−'}${goal.delta.abs()})',
              ),
          ],
          selected: current,
          onChanged: (goal) => onGoal(goal!),
        ),
        SizedBox(height: m.s4),
        NumberField(
          label: 'السعرات اليومية',
          controller: controller,
          unit: 'سعرة',
          min: 500,
          max: 6000,
          decimals: 0,
          showOptional: false,
          hint: pinned ? null : '${maintenance.round()} (الثبات)',
          helper: pinned ? null : 'يتبع سعرات الثبات تلقائيًا حتى تُدخل رقمًا',
          onChanged: (_) => onTyped(),
        ),
        if (pinned)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.ghost(
              label: 'العودة لسعرات الثبات',
              icon: Icons.restart_alt,
              onPressed: onReset,
            ),
          ),
        if (delta.abs() >= 1) ...[
          SizedBox(height: m.s2),
          _Note(
            tone: delta < 0 ? _Tone.accent : _Tone.warning,
            icon: delta < 0 ? Icons.trending_down : Icons.trending_up,
            text:
                '${delta < 0 ? 'عجز' : 'فائض'} ${delta.abs().round()} سعرة يوميًا '
                '≈ ${weekly.abs().toStringAsFixed(2)} كغ في الأسبوع (تقديري)',
          ),
        ],
      ],
    );
  }
}

class _MacroSection extends StatelessWidget {
  const _MacroSection({
    required this.protein,
    required this.carb,
    required this.fat,
    required this.split,
    required this.onChanged,
  });

  final TextEditingController protein;
  final TextEditingController carb;
  final TextEditingController fat;
  final MacroSplit split;
  final ValueChanged<double?> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final tone = split.isValid ? p.success : p.danger;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'توزيع الماكروز (%)'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, (c, label)) in [
              (protein, 'بروتين'),
              (carb, 'كارب'),
              (fat, 'دهون'),
            ].indexed) ...[
              if (i > 0) SizedBox(width: m.s3),
              Expanded(
                child: NumberField(
                  label: label,
                  controller: c,
                  unit: '٪',
                  min: 0,
                  max: 100,
                  showOptional: false,
                  onChanged: onChanged,
                ),
              ),
            ],
          ],
        ),
        SizedBox(height: m.s2),
        Semantics(
          liveRegion: true,
          child: Row(
            children: [
              Icon(
                split.isValid
                    ? Icons.check_circle_outline
                    : Icons.error_outline,
                size: m.iconSmall,
                color: tone,
              ),
              SizedBox(width: m.s1),
              Expanded(
                child: Text(
                  split.isValid
                      ? 'المجموع ١٠٠٪'
                      : 'المجموع ${split.total.toStringAsFixed(0)}٪ — يجب أن يكون ١٠٠٪',
                  style: context.text.labelMedium?.copyWith(color: tone),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The three anchor groups, plus the fat level of milk and meat — which
/// changes how many fat exchanges are left over.
class _ExchangeInputSection extends StatelessWidget {
  const _ExchangeInputSection({
    required this.milk,
    required this.vegetable,
    required this.fruit,
    required this.onChanged,
    required this.milkFat,
    required this.meatFat,
    required this.onMilkFat,
    required this.onMeatFat,
    required this.carbPortion,
    required this.methodGrams,
    required this.effectiveGrams,
    required this.overridden,
    required this.onPreset,
    required this.onClearPortion,
  });

  final TextEditingController milk;
  final TextEditingController vegetable;
  final TextEditingController fruit;
  final ValueChanged<double?> onChanged;
  final MilkFat milkFat;
  final MeatFat meatFat;
  final ValueChanged<MilkFat> onMilkFat;
  final ValueChanged<MeatFat> onMeatFat;
  final TextEditingController carbPortion;

  /// What the chosen convention would use on its own.
  final int methodGrams;

  /// What is actually in force once any override is applied.
  final double effectiveGrams;

  final bool overridden;
  final ValueChanged<int> onPreset;
  final VoidCallback onClearPortion;

  /// Common portion units: the UK 10 g portion, the US 15 g list
  /// exchange, and the 30 g portion some practices count in.
  static const _presets = [10, 15, 30];

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final factor = effectiveGrams / starchListCarbGrams;
    final scaled = ExchangeSolver.starchFor(effectiveGrams);

    int? preset;
    for (final g in _presets) {
      if ((effectiveGrams - g).abs() < 0.001 && overridden) preset = g;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'الحصص الغذائية — ما تحدده أنت'),
        const _SectionIntro(
          'النشويات والبروتين والدهون تُحسب مما يتبقّى، بهذا الترتيب',
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, (c, group)) in [
              (milk, ExchangeGroup.milk),
              (vegetable, ExchangeGroup.vegetable),
              (fruit, ExchangeGroup.fruit),
            ].indexed) ...[
              if (i > 0) SizedBox(width: m.s3),
              Expanded(
                child: NumberField(
                  label: group.labelAr,
                  controller: c,
                  unit: 'حصة',
                  min: 0,
                  max: 20,
                  showOptional: false,
                  onChanged: onChanged,
                ),
              ),
            ],
          ],
        ),
        SizedBox(height: m.s4),
        AppDropdown<MilkFat>(
          label: 'نوع الحليب',
          value: milkFat,
          items: [
            for (final v in MilkFat.values)
              (v, '${v.labelAr} — ${v.fatGrams.round()} غ دهن'),
          ],
          onChanged: (v) => onMilkFat(v ?? milkFat),
        ),
        SizedBox(height: m.s4),
        AppDropdown<MeatFat>(
          label: 'نوع البروتين',
          value: meatFat,
          items: [
            for (final v in MeatFat.values)
              (v, '${v.labelAr} — ${v.fatGrams.round()} غ دهن'),
          ],
          onChanged: (v) => onMeatFat(v ?? meatFat),
        ),
        SizedBox(height: m.s6),
        // Lets the dietitian work in their own portion unit instead of the
        // convention's default.
        NumberField(
          label: 'غرامات الكارب في حصة النشويات',
          controller: carbPortion,
          unit: 'غ',
          min: 1,
          max: 60,
          showOptional: false,
          hint: '$methodGrams',
          helper: 'اختياري. بلا إدخال تتبع الطريقة المختارة ($methodGrams غ).',
          onChanged: onChanged,
        ),
        SizedBox(height: m.s2),
        Row(
          children: [
            Expanded(
              child: ChoiceChipRow<int?>(
                options: [for (final g in _presets) (g, '$g غ')],
                selected: preset,
                onChanged: (g) => onPreset(g!),
              ),
            ),
            if (overridden)
              AppButton.ghost(
                label: 'العودة لافتراضي الطريقة',
                icon: Icons.restart_alt,
                onPressed: onClearPortion,
              ),
          ],
        ),
        SizedBox(height: m.s2),
        _Note(
          text:
              'حصة النشويات = ×${CalcStep.n(factor, places: 3)} من حصة '
              'القائمة المنشورة (١٥غ): كارب '
              '${CalcStep.n(scaled.carbGrams, places: 1)} · بروتين '
              '${CalcStep.n(scaled.proteinGrams, places: 1)} · دهون '
              '${CalcStep.n(scaled.fatGrams, places: 1)} غ.\n'
              'يخصّ النشويات والقراءة فقط — الحليب والخضار والفواكه تبقى على '
              'قيمها المنشورة لأن عددها أنت تحدده.',
        ),
      ],
    );
  }
}

class _EmptyResults extends StatelessWidget {
  const _EmptyResults();

  @override
  Widget build(BuildContext context) {
    return const Panel(
      children: [
        StateMessage(
          icon: Icons.calculate_outlined,
          title: 'أدخل العمر والطول والوزن لعرض النتائج',
          body: 'تظهر هنا الطاقة والماكروز والحصص اليومية، مع خطوات كل حساب.',
        ),
      ],
    );
  }
}

/// A label, the line that qualifies it, and its value at the end.
class _ValueRow extends StatelessWidget {
  const _ValueRow({required this.label, required this.value, this.hint});

  final String label;
  final String value;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final hint = this.hint;
    return MergeSemantics(
      child: AppListRow(
        title: label,
        subtitle: hint == null || hint.isEmpty ? null : hint,
        titleStyle: context.text.bodyLarge,
        trailing: Text(value, style: context.numbers.figure),
      ),
    );
  }
}

/// A steps panel sitting as the last row of a results panel.
class _StepsRow extends StatelessWidget {
  const _StepsRow({
    required this.steps,
    required this.expanded,
    required this.onToggle,
    this.title,
  });

  final List<CalcStep> steps;
  final bool expanded;
  final VoidCallback onToggle;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return Padding(
      padding: EdgeInsetsDirectional.symmetric(horizontal: m.s4),
      child: title == null
          ? CalcStepsPanel(steps: steps, expanded: expanded, onToggle: onToggle)
          : CalcStepsPanel(
              steps: steps,
              expanded: expanded,
              onToggle: onToggle,
              title: title!,
            ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({
    required this.results,
    required this.split,
    required this.activity,
    required this.usesChildActivity,
    required this.targetKcal,
    required this.exchanges,
    required this.macroSteps,
    required this.openPanels,
    required this.onTogglePanel,
  });

  final _Computed results;
  final MacroSplit split;
  final ActivityLevel activity;
  final bool usesChildActivity;
  final double targetKcal;
  final ExchangeSolution? exchanges;

  /// How the calorie target became grams. Emitted by the split itself.
  final List<CalcStep> macroSteps;

  final Set<String> openPanels;
  final ValueChanged<String> onTogglePanel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final estimate = results.estimate;
    final isAdjusted = (targetKcal - estimate.totalKcal).abs() >= 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          children: [
            Padding(
              padding: EdgeInsetsDirectional.all(m.s4),
              child: MergeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAdjusted ? 'السعرات المستهدفة' : 'سعرات الثبات',
                      style: context.text.titleSmall,
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '${targetKcal.round()}',
                          style: context.numbers.figureLarge,
                        ),
                        SizedBox(width: m.s2),
                        Text(
                          'سعرة حرارية',
                          style: context.text.bodyMedium?.copyWith(
                            color: p.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            _ValueRow(
              label: 'مؤشر كتلة الجسم (BMI)',
              value: results.bmi.toStringAsFixed(1),
              hint: results.isChild
                  // WHO adult cut-offs do not apply to a growing child;
                  // that needs age-and-sex percentiles, which this app
                  // does not carry.
                  ? 'للأطفال يُقرأ بمنحنيات النمو، لا بفئات البالغين'
                  : results.band.labelAr,
            ),
            if (isAdjusted)
              _ValueRow(
                label: 'سعرات الثبات',
                value: '${estimate.totalKcal.round()}',
                hint: 'قبل العجز أو الفائض',
              ),
            if (estimate.restingKcal != null)
              _ValueRow(
                label: 'الأيض الأساسي',
                value: '${estimate.restingKcal!.round()}',
                hint: estimate.restingLabelAr,
              ),
            _ValueRow(
              label: 'طريقة الحساب',
              value: estimate.method.labelAr,
              hint: estimate.basisAr,
            ),
            if (!usesChildActivity)
              _ValueRow(
                label: 'عامل النشاط',
                value: '×${activity.factor}',
                hint: activity.labelAr,
              ),
            _StepsRow(
              steps: [results.bmiStep, ...estimate.steps],
              expanded: openPanels.contains('energy'),
              onToggle: () => onTogglePanel('energy'),
            ),
          ],
        ),
        _Comparison(chosen: estimate, other: results.comparison),
        const SectionHeader(title: 'الماكروز اليومية'),
        if (split.isValid)
          Panel(
            children: [
              for (final (label, percent, grams) in [
                (
                  'بروتين',
                  split.proteinPercent,
                  split.proteinGrams(targetKcal),
                ),
                ('كربوهيدرات', split.carbPercent, split.carbGrams(targetKcal)),
                ('دهون', split.fatPercent, split.fatGrams(targetKcal)),
              ])
                _ValueRow(
                  label: label,
                  hint: '${percent.toStringAsFixed(0)}٪ من السعرات',
                  value: '${grams.round()} غ',
                ),
              _StepsRow(
                steps: macroSteps,
                expanded: openPanels.contains('macros'),
                onToggle: () => onTogglePanel('macros'),
              ),
            ],
          )
        else
          const _Note(
            tone: _Tone.danger,
            icon: Icons.error_outline,
            text: 'صحّح النسب ليصبح مجموعها ١٠٠٪',
          ),
        if (exchanges != null)
          _ExchangeResults(
            solution: exchanges!,
            expanded: openPanels.contains('exchanges'),
            onToggle: () => onTogglePanel('exchanges'),
          ),
      ],
    );
  }
}

/// What the other convention would have said. Supporting both methods is
/// only useful if the dietitian can see the size of the disagreement.
class _Comparison extends StatelessWidget {
  const _Comparison({required this.chosen, required this.other});

  final EnergyEstimate chosen;
  final EnergyEstimate other;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final delta = other.totalKcal - chosen.totalKcal;
    final agrees = delta.abs() < 25;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'مقارنة الطريقتين'),
        Panel(
          children: [
            for (final (e, selected) in [(chosen, true), (other, false)])
              MergeSemantics(
                child: AppListRow(
                  title: e.method.labelAr,
                  subtitle: e.basisAr,
                  selected: selected,
                  titleStyle: selected
                      ? context.text.titleMedium
                      : context.text.bodyLarge,
                  trailing: Text(
                    '${e.totalKcal.round()}',
                    style: context.numbers.figure.copyWith(
                      color: selected ? null : context.palette.inkMuted,
                    ),
                  ),
                ),
              ),
          ],
        ),
        SizedBox(height: m.s2),
        _Note(
          tone: agrees ? _Tone.success : _Tone.warning,
          icon: agrees ? Icons.check_circle_outline : Icons.compare_arrows,
          text: agrees
              ? 'الطريقتان متقاربتان (فرق ${delta.abs().round()} سعرة) '
                    '— الاختيار لا يغيّر الخطة عمليًا'
              : 'فرق ${delta.abs().round()} سعرة بين الطريقتين '
                    '— اختر ما تعمل به عادةً',
        ),
      ],
    );
  }
}

/// The solved exchange prescription: the counts, and honestly how far the
/// rounded counts land from the macro target.
class _ExchangeResults extends StatelessWidget {
  const _ExchangeResults({
    required this.solution,
    required this.expanded,
    required this.onToggle,
  });

  final ExchangeSolution solution;
  final bool expanded;
  final VoidCallback onToggle;

  static String _signed(double v) {
    final r = v.round();
    if (r == 0) return '±0';
    return r > 0 ? '+$r' : '$r';
  }

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final d = solution.delta;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'الحصص اليومية'),
        _SectionIntro(
          'الكارب = ${solution.carbPortions.toStringAsFixed(1)} حصة '
          '(${CalcStep.n(solution.carbPortionGrams)} غ للحصة)'
          '${solution.usesCustomPortion ? ' — وحدة مخصّصة' : ''}',
        ),
        Panel(
          children: [
            for (final group in ExchangeGroup.values)
              _ExchangeRow(solution: solution, group: group),
            _StepsRow(
              steps: solution.steps,
              expanded: expanded,
              onToggle: onToggle,
              title: 'كيف تم توزيع الحصص؟',
            ),
          ],
        ),
        SizedBox(height: m.s2),
        _Note(
          title: 'ما تحققه هذه الحصص فعليًا',
          text:
              'كارب ${solution.achieved.carb.round()} غ (${_signed(d.carb)}) · '
              'بروتين ${solution.achieved.protein.round()} غ (${_signed(d.protein)}) · '
              'دهون ${solution.achieved.fat.round()} غ (${_signed(d.fat)})\n'
              'تقريب الحصص لأنصاف لا يصيب الهدف بالضبط — هذا هو الفرق الحقيقي.',
        ),
        if (solution.overshot.isNotEmpty) ...[
          SizedBox(height: m.s2),
          _Note(
            tone: _Tone.danger,
            icon: Icons.warning_amber_outlined,
            text:
                'الحصص المحددة استهلكت الهدف قبل '
                '${solution.overshot.map((g) => g.labelAr).join(' و')} — '
                'قلّل الحليب أو الخضار أو الفواكه، أو ارفع السعرات.',
          ),
        ],
      ],
    );
  }
}

/// One exchange group: whether the dietitian set it or it was solved, what
/// one portion carries, and how many portions a day.
class _ExchangeRow extends StatelessWidget {
  const _ExchangeRow({required this.solution, required this.group});

  final ExchangeSolution solution;
  final ExchangeGroup group;

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = context.metrics;
    final value = ExchangeSolver.valueOf(
      group,
      milkFat: solution.milkFat,
      meatFat: solution.meatFat,
      carbPortionGrams: solution.carbPortionGrams,
    );
    final count = solution.countOf(group);
    final anchor = group.isAnchor;

    return MergeSemantics(
      child: AppListRow(
        title: group.labelAr,
        titleStyle: context.text.bodyLarge,
        subtitle:
            'كارب ${CalcStep.n(value.carbGrams, places: 1)} · بروتين '
            '${CalcStep.n(value.proteinGrams, places: 1)} · دهون '
            '${CalcStep.n(value.fatGrams, places: 1)} غ',
        leading: DecoratedBox(
          decoration: ShapeDecoration(
            color: anchor ? p.accentWeak : p.sunken,
            shape: m.pill,
          ),
          child: Padding(
            padding: EdgeInsetsDirectional.symmetric(
              horizontal: m.s2,
              vertical: m.s1 / 2,
            ),
            child: Text(
              anchor ? 'محدَّد' : 'محسوب',
              style: context.text.labelSmall?.copyWith(
                color: anchor ? p.accent : p.inkMuted,
              ),
            ),
          ),
        ),
        trailing: Text(
          _fmt(count),
          style: context.numbers.figure.copyWith(
            color: count == 0 ? p.inkMuted : null,
          ),
        ),
      ),
    );
  }
}
