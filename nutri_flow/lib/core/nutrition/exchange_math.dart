/// The exchange (حصص) layer that sits between a macro split in grams and a
/// day's meals.
///
/// Grams are what the equations produce, but not what a patient eats or a
/// dietitian writes. The exchange system converts grams into counted
/// portions of six food groups, and those counts are what get spread over
/// the days of a plan.
///
/// Per-exchange values are the American exchange lists (originally ADA /
/// American Dietetic Association, now the Academy of Nutrition and
/// Dietetics "Choose Your Foods" food lists). The UK's own counting system
/// defines only grams of carbohydrate per portion — it has no protein or
/// fat per portion — so there is no British exchange table to swap in. The
/// method choice therefore changes [CalcMethod.carbPortionGrams] (the
/// carb-counting readout) and the energy equation, not these values.
///
/// Published exchange energies are rounded and do not exactly equal
/// 4/4/9 kcal of the grams listed beside them (skim milk is listed at
/// 90 kcal where its 12 g carb + 8 g protein come to 80). The solve below
/// is driven off the **grams**, which is what the lists are built to make
/// interchangeable; [ExchangeValue.kcal] is carried for display only.
library;

import 'package:nutri_flow/core/nutrition/calc_step.dart';
import 'package:nutri_flow/core/nutrition/energy_calculator.dart'
    show CalcMethod;
import 'package:nutri_flow/core/nutrition/nutrition_math.dart';

/// Fat level of a milk exchange. Carbohydrate and protein are identical
/// across the three; only fat and energy move.
enum MilkFat {
  skim('خالي الدسم', 0, 90),
  lowFat('قليل الدسم', 5, 120),
  whole('كامل الدسم', 8, 150);

  const MilkFat(this.labelAr, this.fatGrams, this.kcal);

  final String labelAr;
  final double fatGrams;
  final double kcal;

  ExchangeValue get value => ExchangeValue(
    carbGrams: 12,
    proteinGrams: 8,
    fatGrams: fatGrams,
    kcal: kcal,
  );
}

/// Fat level of a meat/protein exchange. All four carry 7 g protein and no
/// carbohydrate; the lists differ only in fat.
enum MeatFat {
  veryLean('قليل الدهن جدًا', 1, 35),
  lean('قليل الدهن', 3, 55),
  mediumFat('متوسط الدهن', 5, 75),
  highFat('عالي الدهن', 8, 100);

  const MeatFat(this.labelAr, this.fatGrams, this.kcal);

  final String labelAr;
  final double fatGrams;
  final double kcal;

  ExchangeValue get value => ExchangeValue(
    carbGrams: 0,
    proteinGrams: 7,
    fatGrams: fatGrams,
    kcal: kcal,
  );
}

/// The macros in one exchange of a group.
class ExchangeValue {
  const ExchangeValue({
    required this.carbGrams,
    required this.proteinGrams,
    required this.fatGrams,
    required this.kcal,
  });

  final double carbGrams;
  final double proteinGrams;
  final double fatGrams;

  /// The energy the published list prints for this exchange. Display only
  /// — see the library note on rounding.
  final double kcal;
}

/// The six exchange groups.
///
/// [milk], [vegetable] and [fruit] are set by the dietitian; [starch],
/// [meat] and [fat] are then solved for, in that order. The order is not
/// cosmetic: each step consumes what the earlier groups already contribute,
/// so meat cannot be known before starch, and fat cannot be known before
/// either.
enum ExchangeGroup {
  milk('milk', 'حليب', isAnchor: true),
  vegetable('vegetable', 'خضار', isAnchor: true),
  fruit('fruit', 'فواكه', isAnchor: true),
  starch('starch', 'نشويات', isAnchor: false),
  meat('meat', 'بروتين', isAnchor: false),
  fat('fat', 'دهون', isAnchor: false);

  const ExchangeGroup(this.value, this.labelAr, {required this.isAnchor});

  /// Stored form, for the `exchange_foods.exchanges` jsonb. Kept separate
  /// from [labelAr] so renaming a label can never orphan saved rows.
  final String value;

  final String labelAr;

  /// True when the dietitian sets the count directly rather than the
  /// solver deriving it.
  final bool isAnchor;

  static const List<ExchangeGroup> anchors = [
    ExchangeGroup.milk,
    ExchangeGroup.vegetable,
    ExchangeGroup.fruit,
  ];

  static const List<ExchangeGroup> solved = [
    ExchangeGroup.starch,
    ExchangeGroup.meat,
    ExchangeGroup.fat,
  ];

  static ExchangeGroup fromValue(String value) => ExchangeGroup.values
      .firstWhere((e) => e.value == value, orElse: () => ExchangeGroup.starch);
}

/// Non-milk, non-meat group values. Starch carries 3 g protein and about
/// 1 g fat, which is exactly why it has to be solved before meat and fat.
const kStarch = ExchangeValue(
  carbGrams: 15,
  proteinGrams: 3,
  fatGrams: 1,
  kcal: 80,
);
const kFruit = ExchangeValue(
  carbGrams: 15,
  proteinGrams: 0,
  fatGrams: 0,
  kcal: 60,
);

/// Non-starchy vegetables. The 2 g of protein is real and is dropped by
/// some secondary tables; leaving it out inflates the meat exchanges.
const kVegetable = ExchangeValue(
  carbGrams: 5,
  proteinGrams: 2,
  fatGrams: 0,
  kcal: 25,
);
const kFat = ExchangeValue(
  carbGrams: 0,
  proteinGrams: 0,
  fatGrams: 5,
  kcal: 45,
);

/// Carbohydrate in one starch exchange of the published list. A custom
/// portion unit is expressed as a multiple of this.
const starchListCarbGrams = 15.0;

/// Macro totals, used both for targets and for what a set of exchanges
/// actually delivers.
class MacroGrams {
  const MacroGrams({
    required this.carb,
    required this.protein,
    required this.fat,
  });

  final double carb;
  final double protein;
  final double fat;

  /// Atwater energy of these grams.
  double get kcal =>
      (carb * NutritionMath.carbKcalPerGram) +
      (protein * NutritionMath.proteinKcalPerGram) +
      (fat * NutritionMath.fatKcalPerGram);

  MacroGrams operator -(MacroGrams other) => MacroGrams(
    carb: carb - other.carb,
    protein: protein - other.protein,
    fat: fat - other.fat,
  );

  static const zero = MacroGrams(carb: 0, protein: 0, fat: 0);

  /// Grams for a calorie target under [split], with the working shown.
  static (MacroGrams, List<CalcStep>) fromSplit({
    required double kcal,
    required MacroSplit split,
  }) {
    final grams = MacroGrams(
      carb: split.carbGrams(kcal),
      protein: split.proteinGrams(kcal),
      fat: split.fatGrams(kcal),
    );

    CalcStep step(String label, double percent, double perGram, double out) =>
        CalcStep(
          label: label,
          expression:
              '${CalcStep.n(kcal)} × ${CalcStep.n(percent)}٪ ÷ '
              '${CalcStep.n(perGram)}',
          result: CalcStep.n(out, places: 1),
          unit: 'غ',
          source: 'معاملات Atwater: بروتين وكارب ٤ · دهون ٩ سعرة/غ',
        );

    return (
      grams,
      [
        step(
          'كربوهيدرات',
          split.carbPercent,
          NutritionMath.carbKcalPerGram,
          grams.carb,
        ),
        step(
          'بروتين',
          split.proteinPercent,
          NutritionMath.proteinKcalPerGram,
          grams.protein,
        ),
        step('دهون', split.fatPercent, NutritionMath.fatKcalPerGram, grams.fat),
      ],
    );
  }
}

/// A full day's exchange prescription and how closely it lands on target.
class ExchangeSolution {
  const ExchangeSolution({
    required this.counts,
    required this.target,
    required this.achieved,
    required this.carbPortions,
    required this.carbPortionGrams,
    required this.milkFat,
    required this.meatFat,
    required this.starchValue,
    required this.overshot,
    required this.steps,
  });

  /// Exchanges per group, already rounded to the step the caller asked for.
  final Map<ExchangeGroup, double> counts;

  /// The grams the macro split asked for.
  final MacroGrams target;

  /// The grams [counts] actually delivers. Rounding exchanges to halves
  /// cannot hit the target exactly, so this is reported rather than
  /// hidden.
  final MacroGrams achieved;

  /// Target carbohydrate expressed in the dietitian's counting unit.
  final double carbPortions;

  /// Grams of carbohydrate per starch portion — 15 (US list), 10 (UK CP),
  /// or whatever the dietitian works in.
  final double carbPortionGrams;

  final MilkFat milkFat;
  final MeatFat meatFat;

  /// The starch exchange as scaled to [carbPortionGrams]. Carried so the
  /// UI prints the portion the solve actually used, not the list default.
  final ExchangeValue starchValue;

  /// Groups whose solved count was clamped at zero because the groups
  /// before them had already used up the target. A plan in this state is
  /// not wrong arithmetic — it means the anchors do not fit the target.
  final Set<ExchangeGroup> overshot;

  /// The arithmetic, in solve order.
  final List<CalcStep> steps;

  MacroGrams get delta => achieved - target;

  double countOf(ExchangeGroup group) => counts[group] ?? 0;

  /// True when the dietitian is working in something other than the
  /// published 15 g list exchange.
  bool get usesCustomPortion =>
      (carbPortionGrams - starchListCarbGrams).abs() > 0.001;

  /// How many list exchanges one of the dietitian's portions is worth.
  double get portionFactor => carbPortionGrams / starchListCarbGrams;

  /// Energy of the exchanges as the published lists price them. Differs a
  /// little from `achieved.kcal` because list energies are rounded.
  double get listedKcal =>
      (countOf(ExchangeGroup.milk) * milkFat.kcal) +
      (countOf(ExchangeGroup.vegetable) * kVegetable.kcal) +
      (countOf(ExchangeGroup.fruit) * kFruit.kcal) +
      (countOf(ExchangeGroup.starch) * starchValue.kcal) +
      (countOf(ExchangeGroup.meat) * meatFat.kcal) +
      (countOf(ExchangeGroup.fat) * kFat.kcal);
}

/// Turns a macro target into exchange counts.
class ExchangeSolver {
  ExchangeSolver._();

  /// Exchanges are written in whole or half portions in practice, so the
  /// solve rounds to halves by default.
  static const defaultStep = 0.5;

  /// The starch exchange scaled to a custom portion unit.
  ///
  /// Protein and fat scale with carbohydrate, which is the nutritionally
  /// correct thing to do: a 30 g portion is simply twice as much of the
  /// same foods on the same list, so it carries twice their protein and
  /// fat. Scaling carbohydrate alone would invent a food.
  static ExchangeValue starchFor(double portionGrams) {
    final f = portionGrams / starchListCarbGrams;
    return ExchangeValue(
      carbGrams: kStarch.carbGrams * f,
      proteinGrams: kStarch.proteinGrams * f,
      fatGrams: kStarch.fatGrams * f,
      kcal: kStarch.kcal * f,
    );
  }

  /// Solve for starch, then meat, then fat.
  ///
  /// [milkExchanges], [vegetableExchanges] and [fruitExchanges] are the
  /// dietitian's anchors. Each solved group takes what the groups before
  /// it have not already supplied, and is clamped at zero — a negative
  /// exchange count is meaningless, so the group is reported in
  /// [ExchangeSolution.overshot] instead.
  ///
  /// [carbPortionGrams] redefines the *starch* portion only, plus the
  /// carbohydrate readout. The anchors keep their published values on
  /// purpose: milk (12 g) and vegetable (5 g) are not on a 15 g grid, and
  /// fruit is a count the dietitian typed — rescaling it would restate
  /// their input without them restating it.
  static ExchangeSolution solve({
    required MacroGrams target,
    required double milkExchanges,
    required double vegetableExchanges,
    required double fruitExchanges,
    MilkFat milkFat = MilkFat.skim,
    MeatFat meatFat = MeatFat.lean,
    double carbPortionGrams = starchListCarbGrams,
    double step = defaultStep,
  }) {
    final milk = milkFat.value;
    final meat = meatFat.value;
    final starch = starchFor(carbPortionGrams);
    final overshot = <ExchangeGroup>{};
    final steps = <CalcStep>[];

    if ((carbPortionGrams - starchListCarbGrams).abs() > 0.001) {
      final portionFactor = carbPortionGrams / starchListCarbGrams;
      steps.add(
        CalcStep(
          label: 'وحدة حصة النشويات',
          expression:
              '${CalcStep.n(carbPortionGrams)} ÷ '
              '${CalcStep.n(starchListCarbGrams)}',
          result: '×${CalcStep.n(portionFactor, places: 3)}',
          note:
              'حصة واحدة = كارب ${CalcStep.n(starch.carbGrams, places: 1)} · '
              'بروتين ${CalcStep.n(starch.proteinGrams, places: 1)} · '
              'دهون ${CalcStep.n(starch.fatGrams, places: 1)} غ. '
              'البروتين والدهن يتضاعفان مع الكارب لأن الحصة الأكبر هي '
              'كمية أكبر من نفس الطعام.',
          source: 'مشتقة من حصة النشويات المنشورة (١٥غ كارب)',
        ),
      );
    }

    // 1 — carbohydrate the anchors already supply.
    final anchorCarb =
        (milkExchanges * milk.carbGrams) +
        (vegetableExchanges * kVegetable.carbGrams) +
        (fruitExchanges * kFruit.carbGrams);

    steps.add(
      CalcStep(
        label: 'كارب المجموعات المحددة',
        expression:
            '${CalcStep.n(milkExchanges)}×${CalcStep.n(milk.carbGrams)} + '
            '${CalcStep.n(vegetableExchanges)}×'
            '${CalcStep.n(kVegetable.carbGrams)} + '
            '${CalcStep.n(fruitExchanges)}×${CalcStep.n(kFruit.carbGrams)}',
        result: CalcStep.n(anchorCarb, places: 1),
        unit: 'غ',
        note: 'حليب · خضار · فواكه — وهي ما تحدده أنت',
      ),
    );

    // 2 — starch fills what is left of the carbohydrate target.
    final carbLeft = _remainder(
      target.carb,
      anchorCarb,
      ExchangeGroup.starch,
      overshot,
    );
    steps.add(
      _remainderStep(
        label: 'الكارب المتبقي للنشويات',
        target: target.carb,
        supplied: anchorCarb,
        left: carbLeft,
        clamped: overshot.contains(ExchangeGroup.starch),
      ),
    );

    final starchExact = carbLeft / starch.carbGrams;
    final starchCount = _round(starchExact, step);
    steps.add(
      _divideStep(
        label: 'حصص النشويات',
        numerator: carbLeft,
        denominator: starch.carbGrams,
        exact: starchExact,
        rounded: starchCount,
        step: step,
      ),
    );

    // 3 — protein already supplied by the carbohydrate groups. Starch and
    // vegetables both carry protein, so this is not just the milk.
    final carbGroupProtein =
        (milkExchanges * milk.proteinGrams) +
        (vegetableExchanges * kVegetable.proteinGrams) +
        (starchCount * starch.proteinGrams);

    steps.add(
      CalcStep(
        label: 'البروتين من مجموعات الكارب',
        expression:
            '${CalcStep.n(milkExchanges)}×${CalcStep.n(milk.proteinGrams)} + '
            '${CalcStep.n(vegetableExchanges)}×'
            '${CalcStep.n(kVegetable.proteinGrams)} + '
            '${CalcStep.n(starchCount)}×'
            '${CalcStep.n(starch.proteinGrams, places: 1)}',
        result: CalcStep.n(carbGroupProtein, places: 1),
        unit: 'غ',
        note:
            'الخضار فيها ٢غ بروتين والنشويات ٣غ لكل حصة قائمة — إسقاطهما '
            'ينفخ حصص البروتين.',
      ),
    );

    final proteinLeft = _remainder(
      target.protein,
      carbGroupProtein,
      ExchangeGroup.meat,
      overshot,
    );
    steps.add(
      _remainderStep(
        label: 'البروتين المتبقي',
        target: target.protein,
        supplied: carbGroupProtein,
        left: proteinLeft,
        clamped: overshot.contains(ExchangeGroup.meat),
      ),
    );

    final meatExact = proteinLeft / meat.proteinGrams;
    final meatCount = _round(meatExact, step);
    steps.add(
      _divideStep(
        label: 'حصص البروتين',
        numerator: proteinLeft,
        denominator: meat.proteinGrams,
        exact: meatExact,
        rounded: meatCount,
        step: step,
      ),
    );

    // 4 — fat already supplied by milk, starch and the meat just solved.
    final otherFat =
        (milkExchanges * milk.fatGrams) +
        (starchCount * starch.fatGrams) +
        (meatCount * meat.fatGrams);

    steps.add(
      CalcStep(
        label: 'الدهون من المجموعات السابقة',
        expression:
            '${CalcStep.n(milkExchanges)}×${CalcStep.n(milk.fatGrams)} + '
            '${CalcStep.n(starchCount)}×'
            '${CalcStep.n(starch.fatGrams, places: 1)} + '
            '${CalcStep.n(meatCount)}×${CalcStep.n(meat.fatGrams)}',
        result: CalcStep.n(otherFat, places: 1),
        unit: 'غ',
        note:
            'حليب ${milkFat.labelAr} · بروتين ${meatFat.labelAr} — '
            'تغيير أي منهما يغيّر حصص الدهون المتبقية.',
      ),
    );

    final fatLeft = _remainder(
      target.fat,
      otherFat,
      ExchangeGroup.fat,
      overshot,
    );
    steps.add(
      _remainderStep(
        label: 'الدهون المتبقية',
        target: target.fat,
        supplied: otherFat,
        left: fatLeft,
        clamped: overshot.contains(ExchangeGroup.fat),
      ),
    );

    final fatExact = fatLeft / kFat.fatGrams;
    final fatCount = _round(fatExact, step);
    steps.add(
      _divideStep(
        label: 'حصص الدهون',
        numerator: fatLeft,
        denominator: kFat.fatGrams,
        exact: fatExact,
        rounded: fatCount,
        step: step,
      ),
    );

    final counts = <ExchangeGroup, double>{
      ExchangeGroup.milk: milkExchanges,
      ExchangeGroup.vegetable: vegetableExchanges,
      ExchangeGroup.fruit: fruitExchanges,
      ExchangeGroup.starch: starchCount,
      ExchangeGroup.meat: meatCount,
      ExchangeGroup.fat: fatCount,
    };

    final achieved = _totals(counts, milk: milk, meat: meat, starch: starch);
    final delta = achieved - target;

    steps.add(
      CalcStep(
        label: 'ما تحققه هذه الحصص فعليًا',
        expression:
            'كارب ${CalcStep.n(achieved.carb, places: 1)} · '
            'بروتين ${CalcStep.n(achieved.protein, places: 1)} · '
            'دهون ${CalcStep.n(achieved.fat, places: 1)}',
        result: CalcStep.n(achieved.kcal),
        unit: 'سعرة',
        note:
            'الفرق عن الهدف: كارب ${CalcStep.signed(delta.carb, places: 1)} · '
            'بروتين ${CalcStep.signed(delta.protein, places: 1)} · '
            'دهون ${CalcStep.signed(delta.fat, places: 1)} غ. '
            'التقريب لا يصيب الهدف بالضبط، وهذا هو الفرق الحقيقي.',
      ),
    );

    return ExchangeSolution(
      counts: counts,
      target: target,
      achieved: achieved,
      carbPortions: target.carb / carbPortionGrams,
      carbPortionGrams: carbPortionGrams,
      milkFat: milkFat,
      meatFat: meatFat,
      starchValue: starch,
      overshot: overshot,
      steps: steps,
    );
  }

  /// What is left of [target] after [supplied], or zero with the group
  /// recorded as overshot.
  static double _remainder(
    double target,
    double supplied,
    ExchangeGroup group,
    Set<ExchangeGroup> overshot,
  ) {
    final left = target - supplied;
    if (left <= 0) {
      overshot.add(group);
      return 0;
    }
    return left;
  }

  static CalcStep _remainderStep({
    required String label,
    required double target,
    required double supplied,
    required double left,
    required bool clamped,
  }) => CalcStep(
    label: label,
    expression:
        '${CalcStep.n(target, places: 1)} − ${CalcStep.n(supplied, places: 1)}',
    result: CalcStep.n(left, places: 1),
    unit: 'غ',
    note: clamped
        ? 'الناتج كان سالبًا (${CalcStep.n(target - supplied, places: 1)}) '
              'فثُبّت على صفر — المجموعات السابقة استهلكت الهدف.'
        : null,
  );

  static CalcStep _divideStep({
    required String label,
    required double numerator,
    required double denominator,
    required double exact,
    required double rounded,
    required double step,
  }) => CalcStep(
    label: label,
    expression:
        '${CalcStep.n(numerator, places: 1)} ÷ '
        '${CalcStep.n(denominator, places: 1)}',
    result: CalcStep.n(rounded),
    unit: 'حصة',
    note: step <= 0
        ? null
        : 'القيمة الدقيقة ${CalcStep.n(exact)} '
              'قُرّبت إلى أقرب ${CalcStep.n(step)}',
  );

  static double _round(double value, double step) {
    // `round()` throws on infinity/NaN; an unbounded target (a huge number
    // typed into a live field) must show as unworkable, not crash the build.
    if (step <= 0 || !value.isFinite) return value;
    return (value / step).round() * step;
  }

  /// The grams a set of counts actually delivers.
  static MacroGrams _totals(
    Map<ExchangeGroup, double> counts, {
    required ExchangeValue milk,
    required ExchangeValue meat,
    required ExchangeValue starch,
  }) {
    final values = <ExchangeGroup, ExchangeValue>{
      ExchangeGroup.milk: milk,
      ExchangeGroup.vegetable: kVegetable,
      ExchangeGroup.fruit: kFruit,
      ExchangeGroup.starch: starch,
      ExchangeGroup.meat: meat,
      ExchangeGroup.fat: kFat,
    };

    var carb = 0.0;
    var protein = 0.0;
    var fat = 0.0;
    for (final entry in counts.entries) {
      final v = values[entry.key]!;
      carb += entry.value * v.carbGrams;
      protein += entry.value * v.proteinGrams;
      fat += entry.value * v.fatGrams;
    }
    return MacroGrams(carb: carb, protein: protein, fat: fat);
  }

  /// Per-exchange values for a group, for display in a legend.
  ///
  /// [carbPortionGrams] only affects starch; see [solve].
  static ExchangeValue valueOf(
    ExchangeGroup group, {
    MilkFat milkFat = MilkFat.skim,
    MeatFat meatFat = MeatFat.lean,
    double carbPortionGrams = starchListCarbGrams,
  }) => switch (group) {
    ExchangeGroup.milk => milkFat.value,
    ExchangeGroup.vegetable => kVegetable,
    ExchangeGroup.fruit => kFruit,
    ExchangeGroup.starch => starchFor(carbPortionGrams),
    ExchangeGroup.meat => meatFat.value,
    ExchangeGroup.fat => kFat,
  };
}
