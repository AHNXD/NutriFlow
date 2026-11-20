import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_style.dart';

void main() {
  Map<String, dynamic> row([Object? style]) => {
    'id': 'p1',
    'patient_name': 'سارة',
    'dietitian_name': 'د. لينا',
    'plan_style': ?style,
  };

  test('the style reads back as stored', () {
    for (final s in PlanStyle.values) {
      expect(Plan.fromMap(row(s.value)).style, s);
      expect(PlanStyle.fromValue(s.value), s);
    }
  });

  test('a row without a style, or an unknown one, is a recipes plan', () {
    expect(Plan.fromMap(row()).style, PlanStyle.recipes);
    expect(Plan.fromMap(row('menu')).style, PlanStyle.recipes);
    expect(PlanStyle.fromValue(null), PlanStyle.recipes);
  });

  test('a new plan sends its style only when it is not the default', () {
    const base = Plan(id: '', patientName: 'سارة', dietitianName: 'د');
    expect(base.toInsertMap().containsKey('plan_style'), isFalse);
    for (final s in [PlanStyle.portions, PlanStyle.mixed]) {
      final plan = Plan(
        id: '',
        patientName: 'سارة',
        dietitianName: 'د',
        style: s,
      );
      expect(plan.toInsertMap()['plan_style'], s.value);
    }
  });

  test('only portions and mixed list dishes and portions in one order', () {
    expect(PlanStyle.recipes.mergesItems, isFalse);
    expect(PlanStyle.portions.mergesItems, isTrue);
    expect(PlanStyle.mixed.mergesItems, isTrue);
  });
}
