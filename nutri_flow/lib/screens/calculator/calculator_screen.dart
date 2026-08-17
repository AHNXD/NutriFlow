import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/nutrition_math.dart';
import '../../theme/app_theme.dart';
import '../../theme/breakpoints.dart';
import '../../widgets/layout.dart';

/// Energy and macro calculator. Reads nothing and writes nothing — it is a
/// bedside tool, so there is no plan to attach to and nothing to save.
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

  /// Calories the macros are divided over. TDEE is only maintenance — a
  /// plan is almost always written against a deficit or a surplus, so the
  /// split has to come off this number, not off TDEE.
  final _target = TextEditingController();

  /// While false the target tracks TDEE, so changing weight or activity
  /// keeps it meaningful. Typing in the field pins it.
  bool _targetPinned = false;

  // A common clinical starting split; the dietitian edits it per patient.
  final _protein = TextEditingController(text: '30');
  final _carb = TextEditingController(text: '40');
  final _fat = TextEditingController(text: '30');

  @override
  void dispose() {
    for (final c in [_age, _height, _weight, _target, _protein, _carb, _fat]) {
      c.dispose();
    }
    super.dispose();
  }

  double? get _weightKg => double.tryParse(_weight.text.trim());
  double? get _heightCm => double.tryParse(_height.text.trim());
  int? get _ageYears => int.tryParse(_age.text.trim());

  bool get _hasBody =>
      (_weightKg ?? 0) > 0 && (_heightCm ?? 0) > 0 && (_ageYears ?? 0) > 0;

  /// The calorie figure the macros divide. Falls back to TDEE until the
  /// dietitian types their own.
  double _targetKcal(double tdee) {
    if (!_targetPinned) return tdee;
    final typed = double.tryParse(_target.text.trim());
    return (typed != null && typed > 0) ? typed : tdee;
  }

  MacroSplit get _split => MacroSplit(
    proteinPercent: double.tryParse(_protein.text.trim()) ?? 0,
    carbPercent: double.tryParse(_carb.text.trim()) ?? 0,
    fatPercent: double.tryParse(_fat.text.trim()) ?? 0,
  );

  @override
  Widget build(BuildContext context) {
    final results = _hasBody ? _compute() : null;

    return Scaffold(
      appBar: AppBar(title: const Text('الآلة الحاسبة الغذائية')),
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
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _SectionCard(
                  title: 'مستوى النشاط',
                  child: Column(
                    children: [
                      // RadioGroup, not per-tile groupValue/onChanged: those
                      // are deprecated as of Flutter 3.32.
                      RadioGroup<ActivityLevel>(
                        groupValue: _activity,
                        onChanged: (v) =>
                            setState(() => _activity = v ?? _activity),
                        child: Column(
                          children: [
                            for (final level in ActivityLevel.values)
                              _activityTile(level),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (results != null)
                  _TargetCard(
                    controller: _target,
                    tdee: results.tdee,
                    target: _targetKcal(results.tdee),
                    pinned: _targetPinned,
                    onGoal: (goal) => setState(() {
                      _targetPinned = true;
                      _target.text = (results.tdee + goal.delta)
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
                  split: _split,
                ),
              ],
            ),
            secondary: results == null
                ? const _EmptyResults()
                : _Results(
                    results: results,
                    split: _split,
                    activity: _activity,
                    targetKcal: _targetKcal(results.tdee),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _activityTile(ActivityLevel level) => RadioListTile<ActivityLevel>(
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
  );

  _Computed _compute() {
    final bmi = NutritionMath.bmi(weightKg: _weightKg!, heightCm: _heightCm!);
    final bmr = NutritionMath.bmr(
      sex: _sex,
      weightKg: _weightKg!,
      heightCm: _heightCm!,
      ageYears: _ageYears!,
    );
    return _Computed(
      bmi: bmi,
      band: NutritionMath.bmiBand(bmi),
      bmr: bmr,
      tdee: NutritionMath.tdee(bmr: bmr, activity: _activity),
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
    required this.band,
    required this.bmr,
    required this.tdee,
  });

  final double bmi;
  final BmiBand band;
  final double bmr;
  final double tdee;
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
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
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

/// Maintenance -> goal -> target. Shows the gap from TDEE and what that
/// gap works out to per week, so a deficit is chosen with its consequence
/// visible rather than as a bare number.
class _TargetCard extends StatelessWidget {
  const _TargetCard({
    required this.controller,
    required this.tdee,
    required this.target,
    required this.pinned,
    required this.onGoal,
    required this.onTyped,
    required this.onReset,
  });

  final TextEditingController controller;
  final double tdee;
  final double target;
  final bool pinned;
  final ValueChanged<CalorieGoal> onGoal;
  final VoidCallback onTyped;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final delta = target - tdee;
    final weekly = NutritionMath.weeklyWeightChangeKg(delta);

    return _SectionCard(
      title: 'السعرات المستهدفة',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'الماكروز تُوزَّع على هذا الرقم. سعرات الثبات ${tdee.round()}.',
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
              hintText: pinned ? null : '${tdee.round()} (الثبات)',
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
    required this.targetKcal,
  });

  final _Computed results;
  final MacroSplit split;
  final ActivityLevel activity;
  final double targetKcal;

  @override
  Widget build(BuildContext context) {
    final kcal = targetKcal;
    final isDeficit = (targetKcal - results.tdee).abs() >= 1;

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
                  isDeficit ? 'السعرات المستهدفة' : 'سعرات الثبات (TDEE)',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${kcal.round()}',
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
                results.band.labelAr,
              ),
              const Divider(height: 20),
              if (isDeficit) ...[
                _row(
                  context,
                  'سعرات الثبات (TDEE)',
                  '${results.tdee.round()}',
                  'قبل العجز أو الفائض',
                ),
                const Divider(height: 20),
              ],
              _row(
                context,
                'الأيض الأساسي (BMR)',
                '${results.bmr.round()}',
                'سعرة — معادلة Mifflin-St Jeor',
              ),
              const Divider(height: 20),
              _row(
                context,
                'عامل النشاط',
                '×${activity.factor}',
                activity.labelAr,
              ),
            ],
          ),
        ),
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
                      split.proteinGrams(kcal),
                      AppColors.blue,
                    ),
                    const SizedBox(height: 10),
                    _macro(
                      context,
                      'كربوهيدرات',
                      split.carbPercent,
                      split.carbGrams(kcal),
                      AppColors.aqua,
                    ),
                    const SizedBox(height: 10),
                    _macro(
                      context,
                      'دهون',
                      split.fatPercent,
                      split.fatGrams(kcal),
                      AppColors.violet,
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
