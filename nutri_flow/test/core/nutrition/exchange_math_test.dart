import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/nutrition/calc_step.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/l10n/app_calc_text.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';

/// The exchange counts here are worked by hand from the published
/// per-exchange values, following the solve order starch -> meat -> fat.
final _text = AppCalcText(lookupAppLocalizations(const Locale('ar')));

void main() {
  // 2000 kcal at 40% carb / 30% protein / 30% fat.
  const target = MacroGrams(carb: 200, protein: 150, fat: 2000 * 0.30 / 9);

  group('per-exchange values', () {
    test('the published lists', () {
      final starch = ExchangeSolver.valueOf(ExchangeGroup.starch);
      // The published list exchange is the unscaled default.
      expect(starch.carbGrams, 15);
      expect(starch.proteinGrams, 3);
      expect(starch.fatGrams, 1);

      final fruit = ExchangeSolver.valueOf(ExchangeGroup.fruit);
      expect(fruit.carbGrams, 15);
      expect(fruit.proteinGrams, 0);

      // The 2 g of vegetable protein is real; dropping it inflates meat.
      final veg = ExchangeSolver.valueOf(ExchangeGroup.vegetable);
      expect(veg.carbGrams, 5);
      expect(veg.proteinGrams, 2);

      expect(ExchangeSolver.valueOf(ExchangeGroup.fat).fatGrams, 5);
    });

    test('milk differs only in fat and energy', () {
      for (final level in MilkFat.values) {
        expect(level.value.carbGrams, 12);
        expect(level.value.proteinGrams, 8);
      }
      expect(MilkFat.skim.value.fatGrams, 0);
      expect(MilkFat.whole.value.fatGrams, 8);
    });

    test('every meat level is 7 g protein and no carbohydrate', () {
      for (final level in MeatFat.values) {
        expect(level.value.proteinGrams, 7);
        expect(level.value.carbGrams, 0);
      }
      expect(MeatFat.lean.value.fatGrams, 3);
      expect(MeatFat.highFat.value.fatGrams, 8);
    });
  });

  group('solve order', () {
    final solution = ExchangeSolver.solve(
      text: _text,
      target: target,
      milkExchanges: 2,
      vegetableExchanges: 3,
      fruitExchanges: 3,
    );

    test('starch takes the carbohydrate the anchors leave', () {
      // Anchors: 2(12) + 3(5) + 3(15) = 84 g carb.
      // Left: 200 - 84 = 116 g -> 116/15 = 7.73 -> 7.5 at a half step.
      expect(solution.countOf(ExchangeGroup.starch), closeTo(7.5, 1e-9));
    });

    test('meat is net of milk, vegetable AND starch protein', () {
      // 2(8) + 3(2) + 7.5(3) = 44.5 g already supplied.
      // Left: 150 - 44.5 = 105.5 -> 105.5/7 = 15.07 -> 15.0.
      expect(solution.countOf(ExchangeGroup.meat), closeTo(15.0, 1e-9));
    });

    test('fat is net of milk, starch and the meat just solved', () {
      // Skim milk 0 + starch 7.5(1) + meat 15(3) = 52.5 g.
      // Target fat 66.67 - 52.5 = 14.17 -> 14.17/5 = 2.83 -> 3.0.
      expect(solution.countOf(ExchangeGroup.fat), closeTo(3.0, 1e-9));
    });

    test('anchors pass through untouched', () {
      expect(solution.countOf(ExchangeGroup.milk), 2);
      expect(solution.countOf(ExchangeGroup.vegetable), 3);
      expect(solution.countOf(ExchangeGroup.fruit), 3);
    });

    test('achieved grams are reported, not assumed to equal the target', () {
      // 24 + 15 + 45 + 112.5 = 196.5 g carb from the rounded counts.
      expect(solution.achieved.carb, closeTo(196.5, 1e-9));
      expect(solution.achieved.protein, closeTo(149.5, 1e-9));
      expect(solution.achieved.fat, closeTo(67.5, 1e-9));

      expect(solution.delta.carb, closeTo(-3.5, 1e-9));
      expect(solution.delta.protein, closeTo(-0.5, 1e-9));
      expect(solution.delta.fat, closeTo(67.5 - target.fat, 1e-9));
    });

    test('nothing overshot on a target the anchors fit inside', () {
      expect(solution.overshot, isEmpty);
    });
  });

  group('the fat level of milk and meat changes the solve', () {
    test('whole milk leaves less room for fat exchanges', () {
      final skim = ExchangeSolver.solve(
        text: _text,
        target: target,
        milkExchanges: 3,
        vegetableExchanges: 3,
        fruitExchanges: 2,
      );
      final whole = ExchangeSolver.solve(
        text: _text,
        target: target,
        milkExchanges: 3,
        vegetableExchanges: 3,
        fruitExchanges: 2,
        milkFat: MilkFat.whole,
      );
      // 3 whole-milk exchanges carry 24 g of fat the skim version does not.
      expect(
        whole.countOf(ExchangeGroup.fat),
        lessThan(skim.countOf(ExchangeGroup.fat)),
      );
      // Carbohydrate and protein are identical across milk levels, so the
      // starch and meat counts must not move.
      expect(
        whole.countOf(ExchangeGroup.starch),
        skim.countOf(ExchangeGroup.starch),
      );
      expect(
        whole.countOf(ExchangeGroup.meat),
        skim.countOf(ExchangeGroup.meat),
      );
    });

    test('high-fat meat leaves less room for fat exchanges', () {
      final lean = ExchangeSolver.solve(
        text: _text,
        target: target,
        milkExchanges: 2,
        vegetableExchanges: 3,
        fruitExchanges: 3,
      );
      final fatty = ExchangeSolver.solve(
        text: _text,
        target: target,
        milkExchanges: 2,
        vegetableExchanges: 3,
        fruitExchanges: 3,
        meatFat: MeatFat.highFat,
      );
      expect(
        fatty.countOf(ExchangeGroup.fat),
        lessThan(lean.countOf(ExchangeGroup.fat)),
      );
    });
  });

  group('anchors that do not fit the target', () {
    test('starch clamps at zero and is reported as overshot', () {
      // 20 milk exchanges alone are 240 g of carbohydrate against a 200 g
      // target, so there is no room for starch at all.
      final s = ExchangeSolver.solve(
        text: _text,
        target: target,
        milkExchanges: 20,
        vegetableExchanges: 0,
        fruitExchanges: 0,
      );
      expect(s.countOf(ExchangeGroup.starch), 0);
      expect(s.overshot, contains(ExchangeGroup.starch));
      // 20(8) = 160 g protein also blows past the 150 g protein target.
      expect(s.countOf(ExchangeGroup.meat), 0);
      expect(s.overshot, contains(ExchangeGroup.meat));
    });

    test('a clamp never produces a negative count', () {
      final s = ExchangeSolver.solve(
        text: _text,
        target: const MacroGrams(carb: 10, protein: 5, fat: 2),
        milkExchanges: 10,
        vegetableExchanges: 10,
        fruitExchanges: 10,
        milkFat: MilkFat.whole,
      );
      for (final group in ExchangeGroup.values) {
        expect(s.countOf(group), greaterThanOrEqualTo(0), reason: '$group');
      }
    });
  });

  group('custom portion unit', () {
    ExchangeSolution at(double grams) => ExchangeSolver.solve(
      text: _text,
      target: target,
      milkExchanges: 2,
      vegetableExchanges: 3,
      fruitExchanges: 3,
      carbPortionGrams: grams,
    );

    test('a portion scales protein and fat with carbohydrate', () {
      // A 30 g portion is twice as much of the same list foods, so it
      // carries twice their protein and fat. Scaling carb alone would
      // invent a food that does not exist.
      final v = ExchangeSolver.starchFor(30);
      expect(v.carbGrams, closeTo(30, 1e-9));
      expect(v.proteinGrams, closeTo(6, 1e-9));
      expect(v.fatGrams, closeTo(2, 1e-9));
      expect(v.kcal, closeTo(160, 1e-9));

      final uk = ExchangeSolver.starchFor(10);
      expect(uk.carbGrams, closeTo(10, 1e-9));
      expect(uk.proteinGrams, closeTo(2, 1e-9));
      expect(uk.fatGrams, closeTo(2 / 3, 1e-9));
    });

    test('30 g portions: starch 116/30 = 3.87 -> 4', () {
      final s = at(30);
      expect(s.countOf(ExchangeGroup.starch), closeTo(4.0, 1e-9));
      // Protein supplied becomes 2(8) + 3(2) + 4(6) = 46, leaving 104.
      expect(s.countOf(ExchangeGroup.meat), closeTo(15.0, 1e-9));
      // Fat supplied becomes 4(2) + 15(3) = 53, leaving 13.67 -> 2.5.
      expect(s.countOf(ExchangeGroup.fat), closeTo(2.5, 1e-9));
      expect(s.carbPortions, closeTo(200 / 30, 1e-9));
      expect(s.portionFactor, closeTo(2, 1e-9));
      expect(s.usesCustomPortion, isTrue);
    });

    test('10 g portions: starch 116/10 = 11.6 -> 11.5', () {
      final s = at(10);
      expect(s.countOf(ExchangeGroup.starch), closeTo(11.5, 1e-9));
      expect(s.carbPortions, closeTo(20, 1e-9));
    });

    test('the unit leaves the anchors alone', () {
      // Fruit is a count the dietitian typed; rescaling it would restate
      // their input. Milk (12 g) and vegetable (5 g) are off the 15 g grid.
      for (final grams in [10.0, 15.0, 30.0]) {
        final s = at(grams);
        expect(s.countOf(ExchangeGroup.milk), 2, reason: '$grams');
        expect(s.countOf(ExchangeGroup.vegetable), 3, reason: '$grams');
        expect(s.countOf(ExchangeGroup.fruit), 3, reason: '$grams');
        // Anchor carbohydrate is therefore identical at every unit.
        expect(
          s.steps.firstWhere((x) => x.label.contains('المحددة')).result,
          '84',
          reason: '$grams',
        );
      }
    });

    test('the list default reports itself as not custom', () {
      final s = at(starchListCarbGrams);
      expect(s.usesCustomPortion, isFalse);
      expect(s.portionFactor, closeTo(1, 1e-9));
      // No unit step is emitted when nothing was overridden.
      expect(s.steps.any((x) => x.label.contains('وحدة')), isFalse);
      expect(at(30).steps.any((x) => x.label.contains('وحدة')), isTrue);
    });
  });

  group('emitted steps', () {
    final solution = ExchangeSolver.solve(
      text: _text,
      target: target,
      milkExchanges: 2,
      vegetableExchanges: 3,
      fruitExchanges: 3,
    );

    test('the solve publishes its own arithmetic', () {
      expect(solution.steps, isNotEmpty);
      for (final step in solution.steps) {
        expect(step.label, isNotEmpty);
        expect(step.expression, isNotEmpty);
        expect(step.result, isNotEmpty);
      }
    });

    test('the final step agrees with the solution it explains', () {
      // Guards the whole point of emitting steps from the computation: a
      // displayed sum that disagrees with the number used would be worse
      // than showing nothing.
      expect(solution.steps.last.result, CalcStep.n(solution.achieved.kcal));
    });

    test('a clamp is explained, not silently rounded away', () {
      final s = ExchangeSolver.solve(
        text: _text,
        target: target,
        milkExchanges: 20,
        vegetableExchanges: 0,
        fruitExchanges: 0,
      );
      final clampNotes = s.steps
          .where((x) => x.note != null && x.note!.contains('سالبًا'))
          .toList();
      expect(clampNotes, isNotEmpty);
    });

    test('rounding is disclosed on every divide', () {
      final divides = solution.steps.where((x) => x.unit == 'حصة');
      expect(divides.length, 3);
      for (final d in divides) {
        expect(d.note, contains('قُرّبت'));
      }
    });
  });

  group('rounding', () {
    test('a zero step keeps the exact solve', () {
      final s = ExchangeSolver.solve(
        text: _text,
        target: target,
        milkExchanges: 2,
        vegetableExchanges: 3,
        fruitExchanges: 3,
        step: 0,
      );
      expect(s.countOf(ExchangeGroup.starch), closeTo(116 / 15, 1e-9));
    });

    test('whole-exchange rounding is available', () {
      final s = ExchangeSolver.solve(
        text: _text,
        target: target,
        milkExchanges: 2,
        vegetableExchanges: 3,
        fruitExchanges: 3,
        step: 1,
      );
      expect(s.countOf(ExchangeGroup.starch), 8);
    });
  });

  group('unworkable input', () {
    test('an unbounded target is reported, not thrown', () {
      // A huge number typed into the live kcal field parses to infinity.
      final s = ExchangeSolver.solve(
        text: _text,
        target: const MacroGrams(
          carb: double.infinity,
          protein: double.infinity,
          fat: double.infinity,
        ),
        milkExchanges: 2,
        vegetableExchanges: 3,
        fruitExchanges: 3,
      );
      expect(s.countOf(ExchangeGroup.starch).isFinite, isFalse);
      expect(s.steps, isNotEmpty);
    });
  });

  group('group metadata', () {
    test('three anchors, three solved, in solve order', () {
      expect(ExchangeGroup.anchors, [
        ExchangeGroup.milk,
        ExchangeGroup.vegetable,
        ExchangeGroup.fruit,
      ]);
      expect(ExchangeGroup.solved, [
        ExchangeGroup.starch,
        ExchangeGroup.meat,
        ExchangeGroup.fat,
      ]);
      for (final g in ExchangeGroup.anchors) {
        expect(g.isAnchor, isTrue);
      }
      for (final g in ExchangeGroup.solved) {
        expect(g.isAnchor, isFalse);
      }
    });
  });
}
