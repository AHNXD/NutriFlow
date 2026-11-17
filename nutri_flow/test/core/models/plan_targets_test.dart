import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/plan_targets.dart';

/// The ranges mirror the plans table's check constraints
/// (supabase/migrations/20261114120000_plan_targets.sql).
void main() {
  test('kcal is storable from 500 to 10000 inclusive', () {
    expect(const PlanTargets(kcal: 499).fitsPlan, isFalse);
    expect(const PlanTargets(kcal: 500).fitsPlan, isTrue);
    expect(const PlanTargets(kcal: 10000).fitsPlan, isTrue);
    expect(const PlanTargets(kcal: 10001).fitsPlan, isFalse);
  });

  test('each macro is storable from 0 to 1000 g; a missing one is fine', () {
    expect(
      const PlanTargets(kcal: 2000, proteinG: 0, carbG: 1000).fitsPlan,
      isTrue,
    );
    expect(const PlanTargets(kcal: 9000, carbG: 1125).macrosFitPlan, isFalse);
    expect(const PlanTargets(kcal: 9000, fatG: -1).macrosFitPlan, isFalse);
    expect(const PlanTargets(kcal: 9000, carbG: 1125).kcalFitsPlan, isTrue);
  });
}
