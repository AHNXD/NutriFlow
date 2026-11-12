import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/calc_step.dart';
import '../../models/energy_equations.dart';
import '../../models/exchange_math.dart';
import '../../models/nutrition_math.dart';
import '../../theme/app_theme.dart';
import '../../theme/breakpoints.dart';
import '../../widgets/calc_steps_panel.dart';
import '../../widgets/layout.dart';

/// Energy, macro and exchange calculator. Reads nothing and writes nothing
/// — it is a bedside tool, so there is no plan to attach to and nothing to
/// save.
class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  final _formKey = GlobalKey<FormState>();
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('الآلة الحاسبة الغذائية'),
        actions: [
          IconButton(
            tooltip: _openPanels.isEmpty
                ? 'إظهار تفاصيل كل الحسابات'
                : 'إخفاء كل التفاصيل',
            icon: Icon(
              _openPanels.isEmpty ? Icons.calculate_outlined : Icons.calculate,
            ),
            onPressed: _toggleAllPanels,
          ),
        ],
      ),
      body: PageBody(
        scrollable: true,
        maxWidth: Breakpoints.maxContentWidth,
        child: Form(
          key: _formKey,
          onChanged: () => setState(() {}),
          child: ResponsiveColumns(
            primary: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _MethodCard(
                  method: _method,
                  onChanged: (m) => setState(() => _method = m),
                ),
                const SizedBox(height: 16),
                _SectionCard(
                  title: 'بيانات المريض/ة',
                  child: Column(
                    children: [
                      SegmentedButton<Sex>(
                        segments: [
                          for (final s in Sex.values)
                            ButtonSegment(value: s, label: Text(s.labelAr)),
                        ],
                        selected: {_sex},
                        onSelectionChanged: (v) =>
                            setState(() => _sex = v.first),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(child: _numberField(_age, 'العمر', 'سنة')),
                          const SizedBox(width: 10),
                          Expanded(child: _numberField(_height, 'الطول', 'سم')),
                          const SizedBox(width: 10),
                          Expanded(child: _numberField(_weight, 'الوزن', 'كغ')),
                        ],
                      ),
                      if (_isChild) ...[
                        const SizedBox(height: 12),
                        _PediatricNote(method: _method, ageYears: _ageYears!),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _ActivityCard(
                  usesChildActivity: _usesChildActivity,
                  activity: _activity,
                  childActivity: _childActivity,
                  sex: _sex,
                  onActivity: (v) => setState(() => _activity = v),
                  onChildActivity: (v) => setState(() => _childActivity = v),
                ),
                const SizedBox(height: 16),
                if (results != null)
                  _TargetCard(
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
                if (results != null) const SizedBox(height: 16),
                _MacroCard(
                  protein: _protein,
                  carb: _carb,
                  fat: _fat,
                  split: split,
                ),
                const SizedBox(height: 16),
                _ExchangeInputCard(
                  milk: _milk,
                  vegetable: _vegetable,
                  fruit: _fruit,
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
            ),
            secondary: results == null
                ? const _EmptyResults()
                : _Results(
                    results: results,
                    split: split,
                    activity: _activity,
                    childActivity: _childActivity,
                    usesChildActivity: _usesChildActivity,
                    sex: _sex,
                    targetKcal: kcal,
                    exchanges: exchanges,
                    macroSteps: macro?.$2 ?? const [],
                    openPanels: _openPanels,
                    onTogglePanel: _togglePanel,
                  ),
          ),
        ),
      ),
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

  Widget _numberField(
    TextEditingController controller,
    String label,
    String suffix,
  ) => TextFormField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
    decoration: InputDecoration(labelText: label, suffixText: suffix),
  );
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child, this.hint});

  final String title;
  final String? hint;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            if (hint != null) ...[
              const SizedBox(height: 4),
              Text(hint!, style: Theme.of(context).textTheme.bodySmall),
            ],
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

/// Picks the convention the whole screen computes under.
class _MethodCard extends StatelessWidget {
  const _MethodCard({required this.method, required this.onChanged});

  final CalcMethod method;
  final ValueChanged<CalcMethod> onChanged;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'طريقة الحساب',
      hint: 'تحدد معادلة الطاقة ووحدة حساب الكارب',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<CalcMethod>(
            segments: [
              for (final m in CalcMethod.values)
                ButtonSegment(value: m, label: Text(m.labelAr)),
            ],
            selected: {method},
            onSelectionChanged: (v) => onChanged(v.first),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.science_outlined,
                size: 16,
                color: AppColors.inkMuted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${method.sourceAr} — حصة الكارب '
                  '${method.carbPortionGrams} غ',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ),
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

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.violet.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.violet),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

/// Activity input. Which ladder is shown depends on the method, because the
/// American child equation takes a PA coefficient inside the formula while
/// every other path multiplies a BMR by a PAL.
class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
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
      return _SectionCard(
        title: 'مستوى النشاط (معامل PA)',
        hint: 'معامل داخل معادلة EER، ويختلف بين الأولاد والبنات',
        // RadioGroup, not per-tile groupValue/onChanged: those are
        // deprecated as of Flutter 3.32.
        child: RadioGroup<ChildActivity>(
          groupValue: childActivity,
          onChanged: (v) => onChildActivity(v ?? childActivity),
          child: Column(
            children: [
              for (final level in ChildActivity.values)
                RadioListTile<ChildActivity>(
                  value: level,
                  contentPadding: EdgeInsets.zero,
                  title: Row(
                    children: [
                      Expanded(child: Text(level.labelAr)),
                      Text(
                        '×${level.coefficient(sex)}',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: AppColors.blue),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return _SectionCard(
      title: 'مستوى النشاط',
      child: RadioGroup<ActivityLevel>(
        groupValue: activity,
        onChanged: (v) => onActivity(v ?? activity),
        child: Column(
          children: [
            for (final level in ActivityLevel.values)
              RadioListTile<ActivityLevel>(
                value: level,
                contentPadding: EdgeInsets.zero,
                title: Row(
                  children: [
                    Expanded(child: Text(level.labelAr)),
                    Text(
                      '×${level.factor}',
                      style: Theme.of(
                        context,
                      ).textTheme.labelMedium?.copyWith(color: AppColors.blue),
                    ),
                  ],
                ),
                subtitle: Text(level.descriptionAr),
              ),
          ],
        ),
      ),
    );
  }
}

/// Maintenance -> goal -> target. Shows the gap from maintenance and what
/// that gap works out to per week, so a deficit is chosen with its
/// consequence visible rather than as a bare number.
class _TargetCard extends StatelessWidget {
  const _TargetCard({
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
    final delta = target - maintenance;
    final weekly = NutritionMath.weeklyWeightChangeKg(delta);

    return _SectionCard(
      title: 'السعرات المستهدفة',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'الماكروز تُوزَّع على هذا الرقم. سعرات الثبات '
            '${maintenance.round()}.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final goal in CalorieGoal.values)
                ActionChip(
                  label: Text(
                    goal.delta == 0
                        ? goal.labelAr
                        : '${goal.labelAr} (${goal.delta > 0 ? '+' : '−'}${goal.delta.abs()})',
                  ),
                  onPressed: () => onGoal(goal),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
            ],
            onChanged: (_) => onTyped(),
            decoration: InputDecoration(
              labelText: 'السعرات المستهدفة',
              suffixText: 'سعرة',
              hintText: pinned ? null : '${maintenance.round()} (الثبات)',
              helperText: pinned
                  ? null
                  : 'يتبع سعرات الثبات تلقائيًا حتى تُدخل رقمًا',
              suffixIcon: pinned
                  ? IconButton(
                      tooltip: 'العودة لسعرات الثبات',
                      icon: const Icon(Icons.restart_alt, size: 20),
                      onPressed: onReset,
                    )
                  : null,
            ),
          ),
          if (delta.abs() >= 1) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: (delta < 0 ? AppColors.blue : AppColors.warning)
                    .withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(AppRadius.control),
              ),
              child: Row(
                children: [
                  Icon(
                    delta < 0 ? Icons.trending_down : Icons.trending_up,
                    size: 18,
                    color: delta < 0 ? AppColors.blue : AppColors.warning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${delta < 0 ? 'عجز' : 'فائض'} ${delta.abs().round()} سعرة يوميًا '
                      '≈ ${weekly.abs().toStringAsFixed(2)} كغ في الأسبوع (تقديري)',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MacroCard extends StatelessWidget {
  const _MacroCard({
    required this.protein,
    required this.carb,
    required this.fat,
    required this.split,
  });

  final TextEditingController protein;
  final TextEditingController carb;
  final TextEditingController fat;
  final MacroSplit split;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'توزيع الماكروز (%)',
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: _pct(protein, 'بروتين')),
              const SizedBox(width: 10),
              Expanded(child: _pct(carb, 'كارب')),
              const SizedBox(width: 10),
              Expanded(child: _pct(fat, 'دهون')),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              split.isValid
                  ? 'المجموع ١٠٠٪ ✓'
                  : 'المجموع ${split.total.toStringAsFixed(0)}٪ — يجب أن يكون ١٠٠٪',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: split.isValid ? AppColors.success : AppColors.danger,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pct(TextEditingController c, String label) => TextFormField(
    controller: c,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
    decoration: InputDecoration(labelText: label, suffixText: '٪'),
  );
}

/// The three anchor groups, plus the fat level of milk and meat — which
/// changes how many fat exchanges are left over.
class _ExchangeInputCard extends StatelessWidget {
  const _ExchangeInputCard({
    required this.milk,
    required this.vegetable,
    required this.fruit,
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
    return _SectionCard(
      title: 'الحصص الغذائية — ما تحدده أنت',
      hint: 'النشويات والبروتين والدهون تُحسب مما يتبقّى، بهذا الترتيب',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: _count(milk, ExchangeGroup.milk.labelAr)),
              const SizedBox(width: 10),
              Expanded(
                child: _count(vegetable, ExchangeGroup.vegetable.labelAr),
              ),
              const SizedBox(width: 10),
              Expanded(child: _count(fruit, ExchangeGroup.fruit.labelAr)),
            ],
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<MilkFat>(
            initialValue: milkFat,
            decoration: const InputDecoration(labelText: 'نوع الحليب'),
            items: [
              for (final v in MilkFat.values)
                DropdownMenuItem(
                  value: v,
                  child: Text('${v.labelAr} — ${v.fatGrams.round()} غ دهن'),
                ),
            ],
            onChanged: (v) => onMilkFat(v ?? milkFat),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<MeatFat>(
            initialValue: meatFat,
            decoration: const InputDecoration(labelText: 'نوع البروتين'),
            items: [
              for (final v in MeatFat.values)
                DropdownMenuItem(
                  value: v,
                  child: Text('${v.labelAr} — ${v.fatGrams.round()} غ دهن'),
                ),
            ],
            onChanged: (v) => onMeatFat(v ?? meatFat),
          ),
          const Divider(height: 26),
          _portionControl(context),
        ],
      ),
    );
  }

  /// Lets the dietitian work in their own portion unit instead of the
  /// convention's default.
  Widget _portionControl(BuildContext context) {
    final factor = effectiveGrams / starchListCarbGrams;
    final scaled = ExchangeSolver.starchFor(effectiveGrams);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'غرامات الكارب في حصة النشويات',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        Text(
          'اختياري. بلا إدخال تتبع الطريقة المختارة ($methodGrams غ).',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final g in _presets)
                    ChoiceChip(
                      label: Text('$g غ'),
                      selected:
                          (effectiveGrams - g).abs() < 0.001 && overridden,
                      onSelected: (_) => onPreset(g),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 92,
              child: TextFormField(
                controller: carbPortion,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: '$methodGrams',
                  suffixIcon: overridden
                      ? IconButton(
                          tooltip: 'العودة لافتراضي الطريقة',
                          icon: const Icon(Icons.restart_alt, size: 18),
                          onPressed: onClearPortion,
                        )
                      : null,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: AppColors.aqua.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
          child: Text(
            'حصة النشويات = ×${CalcStep.n(factor, places: 3)} من حصة '
            'القائمة المنشورة (١٥غ): كارب '
            '${CalcStep.n(scaled.carbGrams, places: 1)} · بروتين '
            '${CalcStep.n(scaled.proteinGrams, places: 1)} · دهون '
            '${CalcStep.n(scaled.fatGrams, places: 1)} غ.\n'
            'يخصّ النشويات والقراءة فقط — الحليب والخضار والفواكه تبقى على '
            'قيمها المنشورة لأن عددها أنت تحدده.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }

  Widget _count(TextEditingController c, String label) => TextFormField(
    controller: c,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
    decoration: InputDecoration(labelText: label, suffixText: 'حصة'),
  );
}

class _EmptyResults extends StatelessWidget {
  const _EmptyResults();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            const Icon(
              Icons.calculate_outlined,
              size: 40,
              color: AppColors.inkMuted,
            ),
            const SizedBox(height: 12),
            Text(
              'أدخل العمر والطول والوزن لعرض النتائج',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({
    required this.results,
    required this.split,
    required this.activity,
    required this.childActivity,
    required this.usesChildActivity,
    required this.sex,
    required this.targetKcal,
    required this.exchanges,
    required this.macroSteps,
    required this.openPanels,
    required this.onTogglePanel,
  });

  final _Computed results;
  final MacroSplit split;
  final ActivityLevel activity;
  final ChildActivity childActivity;
  final bool usesChildActivity;
  final Sex sex;
  final double targetKcal;
  final ExchangeSolution? exchanges;

  /// How the calorie target became grams. Emitted by the split itself.
  final List<CalcStep> macroSteps;

  final Set<String> openPanels;
  final ValueChanged<String> onTogglePanel;

  @override
  Widget build(BuildContext context) {
    final estimate = results.estimate;
    final isAdjusted = (targetKcal - estimate.totalKcal).abs() >= 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          clipBehavior: Clip.antiAlias,
          child: Container(
            decoration: const BoxDecoration(gradient: AppColors.blueGradient),
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(
                  isAdjusted ? 'السعرات المستهدفة' : 'سعرات الثبات',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${targetKcal.round()}',
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'سعرة حرارية',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _SectionCard(
          title: 'النتائج',
          child: Column(
            children: [
              _row(
                context,
                'مؤشر كتلة الجسم (BMI)',
                results.bmi.toStringAsFixed(1),
                results.isChild
                    // WHO adult cut-offs do not apply to a growing child;
                    // that needs age-and-sex percentiles, which this app
                    // does not carry.
                    ? 'للأطفال يُقرأ بمنحنيات النمو، لا بفئات البالغين'
                    : results.band.labelAr,
              ),
              const Divider(height: 20),
              if (isAdjusted) ...[
                _row(
                  context,
                  'سعرات الثبات',
                  '${estimate.totalKcal.round()}',
                  'قبل العجز أو الفائض',
                ),
                const Divider(height: 20),
              ],
              if (estimate.restingKcal != null) ...[
                _row(
                  context,
                  'الأيض الأساسي',
                  '${estimate.restingKcal!.round()}',
                  estimate.restingLabelAr ?? '',
                ),
                const Divider(height: 20),
              ],
              _row(
                context,
                'طريقة الحساب',
                estimate.method.labelAr,
                estimate.basisAr,
              ),
              if (!usesChildActivity) ...[
                const Divider(height: 20),
                _row(
                  context,
                  'عامل النشاط',
                  '×${activity.factor}',
                  activity.labelAr,
                ),
              ],
              const Divider(height: 20),
              CalcStepsPanel(
                steps: [results.bmiStep, ...estimate.steps],
                expanded: openPanels.contains('energy'),
                onToggle: () => onTogglePanel('energy'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _ComparisonCard(chosen: estimate, other: results.comparison),
        const SizedBox(height: 12),
        _SectionCard(
          title: 'الماكروز اليومية',
          child: split.isValid
              ? Column(
                  children: [
                    _macro(
                      context,
                      'بروتين',
                      split.proteinPercent,
                      split.proteinGrams(targetKcal),
                      AppColors.blue,
                    ),
                    const SizedBox(height: 10),
                    _macro(
                      context,
                      'كربوهيدرات',
                      split.carbPercent,
                      split.carbGrams(targetKcal),
                      AppColors.aqua,
                    ),
                    const SizedBox(height: 10),
                    _macro(
                      context,
                      'دهون',
                      split.fatPercent,
                      split.fatGrams(targetKcal),
                      AppColors.violet,
                    ),
                    const Divider(height: 20),
                    CalcStepsPanel(
                      steps: macroSteps,
                      expanded: openPanels.contains('macros'),
                      onToggle: () => onTogglePanel('macros'),
                    ),
                  ],
                )
              : Text(
                  'صحّح النسب ليصبح مجموعها ١٠٠٪',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: AppColors.danger),
                ),
        ),
        if (exchanges != null) ...[
          const SizedBox(height: 12),
          _ExchangeResultCard(
            solution: exchanges!,
            expanded: openPanels.contains('exchanges'),
            onToggle: () => onTogglePanel('exchanges'),
          ),
        ],
      ],
    );
  }

  Widget _row(BuildContext context, String label, String value, String hint) =>
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.bodyMedium),
                Text(hint, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(color: AppColors.navy),
          ),
        ],
      );

  Widget _macro(
    BuildContext context,
    String label,
    double percent,
    double grams,
    Color color,
  ) => Row(
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 10),
      Expanded(child: Text(label)),
      Text(
        '${percent.toStringAsFixed(0)}٪',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(width: 12),
      Text(
        '${grams.round()} غ',
        style: Theme.of(
          context,
        ).textTheme.titleSmall?.copyWith(color: AppColors.navy),
      ),
    ],
  );
}

/// What the other convention would have said. Supporting both methods is
/// only useful if the dietitian can see the size of the disagreement.
class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard({required this.chosen, required this.other});

  final EnergyEstimate chosen;
  final EnergyEstimate other;

  @override
  Widget build(BuildContext context) {
    final delta = other.totalKcal - chosen.totalKcal;
    final agrees = delta.abs() < 25;

    return _SectionCard(
      title: 'مقارنة الطريقتين',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _line(context, chosen, selected: true),
          const SizedBox(height: 8),
          _line(context, other, selected: false),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: (agrees ? AppColors.success : AppColors.warning)
                  .withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
            child: Row(
              children: [
                Icon(
                  agrees ? Icons.check_circle_outline : Icons.compare_arrows,
                  size: 18,
                  color: agrees ? AppColors.success : AppColors.warning,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    agrees
                        ? 'الطريقتان متقاربتان (فرق ${delta.abs().round()} سعرة) '
                              '— الاختيار لا يغيّر الخطة عمليًا'
                        : 'فرق ${delta.abs().round()} سعرة بين الطريقتين '
                              '— اختر ما تعمل به عادةً',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(
    BuildContext context,
    EnergyEstimate e, {
    required bool selected,
  }) => Row(
    children: [
      Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        size: 16,
        color: selected ? AppColors.blue : AppColors.inkMuted,
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              e.method.labelAr,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
            Text(e.basisAr, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
      Text(
        '${e.totalKcal.round()}',
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: selected ? AppColors.navy : AppColors.inkMuted,
        ),
      ),
    ],
  );
}

/// The solved exchange prescription: the counts, and honestly how far the
/// rounded counts land from the macro target.
class _ExchangeResultCard extends StatelessWidget {
  const _ExchangeResultCard({
    required this.solution,
    required this.expanded,
    required this.onToggle,
  });

  final ExchangeSolution solution;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'الحصص اليومية',
      hint:
          'الكارب = ${solution.carbPortions.toStringAsFixed(1)} حصة '
          '(${CalcStep.n(solution.carbPortionGrams)} غ للحصة)'
          '${solution.usesCustomPortion ? ' — وحدة مخصّصة' : ''}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final group in ExchangeGroup.values) ...[
            _exchangeRow(context, group),
            if (group != ExchangeGroup.values.last) const Divider(height: 16),
          ],
          const SizedBox(height: 12),
          _deltaBox(context),
          if (solution.overshot.isNotEmpty) ...[
            const SizedBox(height: 10),
            _overshootBox(context),
          ],
          const Divider(height: 22),
          CalcStepsPanel(
            steps: solution.steps,
            expanded: expanded,
            onToggle: onToggle,
            title: 'كيف تم توزيع الحصص؟',
          ),
        ],
      ),
    );
  }

  Widget _exchangeRow(BuildContext context, ExchangeGroup group) {
    final value = ExchangeSolver.valueOf(
      group,
      milkFat: solution.milkFat,
      meatFat: solution.meatFat,
      carbPortionGrams: solution.carbPortionGrams,
    );
    final count = solution.countOf(group);

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: (group.isAnchor ? AppColors.aqua : AppColors.blue)
                .withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            group.isAnchor ? 'محدَّد' : 'محسوب',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: group.isAnchor ? AppColors.aqua : AppColors.blue,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(group.labelAr),
              Text(
                'كارب ${CalcStep.n(value.carbGrams, places: 1)} · بروتين '
                '${CalcStep.n(value.proteinGrams, places: 1)} · دهون '
                '${CalcStep.n(value.fatGrams, places: 1)} غ',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        Text(
          _fmt(count),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: count == 0 ? AppColors.inkMuted : AppColors.navy,
          ),
        ),
      ],
    );
  }

  Widget _deltaBox(BuildContext context) {
    final d = solution.delta;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.inkMuted.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ما تحققه هذه الحصص فعليًا',
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'كارب ${solution.achieved.carb.round()} غ (${_signed(d.carb)}) · '
            'بروتين ${solution.achieved.protein.round()} غ (${_signed(d.protein)}) · '
            'دهون ${solution.achieved.fat.round()} غ (${_signed(d.fat)})',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            'تقريب الحصص لأنصاف لا يصيب الهدف بالضبط — هذا هو الفرق الحقيقي.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _overshootBox(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(
      color: AppColors.danger.withValues(alpha: 0.09),
      borderRadius: BorderRadius.circular(AppRadius.control),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.warning_amber_rounded,
          size: 18,
          color: AppColors.danger,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'الحصص المحددة استهلكت الهدف قبل '
            '${solution.overshot.map((g) => g.labelAr).join(' و')} — '
            'قلّل الحليب أو الخضار أو الفواكه، أو ارفع السعرات.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    ),
  );

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  static String _signed(double v) {
    final r = v.round();
    if (r == 0) return '±0';
    return r > 0 ? '+$r' : '$r';
  }
}
