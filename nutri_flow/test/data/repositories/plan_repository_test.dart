import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_style.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/data/repositories/plan_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fake_supabase.dart';

Map<String, dynamic> day(String id, int n, {List<Object>? blocks}) => {
  'id': id,
  'plan_id': 'p1',
  'day_number': n,
  'motivational_text': null,
  'meals': [
    {'id': 'm-$id-2', 'plan_day_id': id, 'meal_type': 'lunch', 'sort_order': 2},
    {
      'id': 'm-$id-1',
      'plan_day_id': id,
      'meal_type': 'breakfast',
      'sort_order': 1,
    },
  ],
  'foods': [
    {
      'id': 'f-$id',
      'plan_day_id': id,
      'meal_type': 'snack',
      'name': 'تمر',
      'exchanges': <Object>[],
    },
    // A row the embed should never carry; skipped, not a crash.
    {'plan_day_id': id},
  ],
  'blocks': ?blocks,
};

Map<String, dynamic> block(String id, String dayId, int position) => {
  'id': id,
  'plan_day_id': dayId,
  'meal_type': 'snack',
  'title': null,
  'position': position,
};

void main() {
  group('fetchPlanDaysWithContent', () {
    test('loads every day with its dishes, foods and blocks in one '
        'request', () async {
      final fake = fakeSupabase(
        (_) => json([
          day('d2', 2, blocks: [block('b2', 'd2', 0)]),
          day('d1', 1, blocks: [block('b1b', 'd1', 1), block('b1a', 'd1', 0)]),
        ]),
      );

      final days = await PlanRepository(
        fake.client,
      ).fetchPlanDaysWithContent('p1');

      expect(fake.requests, hasLength(1));
      final url = fake.requests.single.url;
      expect(url.path, '/rest/v1/plan_days');
      expect(url.queryParameters['plan_id'], 'eq.p1');
      final select = url.queryParameters['select']!;
      expect(select, contains('meals:plan_meals!plan_meals_plan_day_id_fkey'));
      expect(
        select,
        contains('foods:meal_food_items!meal_food_items_plan_day_id_fkey'),
      );
      expect(select, contains('blocks:day_meals!day_meals_plan_day_id_fkey'));
      expect(url.queryParameters['order'], 'day_number.asc.nullslast');
      // Ties broken by id, as the PDF does (app/plan_repository.py).
      expect(
        url.queryParameters['meals.order'],
        'sort_order.asc.nullslast,id.asc.nullslast',
      );
      expect(
        url.queryParameters['foods.order'],
        'sort_order.asc.nullslast,id.asc.nullslast',
      );

      expect([for (final d in days) d.id], ['d1', 'd2']);
      final first = days.first;
      expect([for (final m in first.meals) m.id], ['m-d1-2', 'm-d1-1']);
      expect(first.meals.first.mealType, MealType.lunch);
      expect([for (final f in first.foods) f.id], ['f-d1']);
      expect([for (final b in first.blocks) b.id], ['b1a', 'b1b']);
    });

    test('falls back to days without blocks on a database before '
        'day_meals', () async {
      final fake = fakeSupabase((request) {
        if (request.url.queryParameters['select']!.contains('day_meals')) {
          return json({
            'code': 'PGRST200',
            'message': 'Could not find a relationship',
          }, status: 400);
        }
        return json([day('d1', 1)]);
      });

      final days = await PlanRepository(
        fake.client,
      ).fetchPlanDaysWithContent('p1');

      expect(fake.requests, hasLength(2));
      expect(days.single.blocks, isEmpty);
      expect(days.single.meals, hasLength(2));
    });

    test('any other failure is not hidden', () async {
      final fake = fakeSupabase(
        (_) => json({
          'code': 'subscription_expired',
          'message': 'انتهى الاشتراك',
        }, status: 402),
      );

      await expectLater(
        PlanRepository(fake.client).fetchPlanDaysWithContent('p1'),
        throwsA(isA<PostgrestException>()),
      );
      expect(fake.requests, hasLength(1));
    });
  });

  group('fetchPlansPage', () {
    test('asks list_plans for one page and reads the total', () async {
      final fake = fakeSupabase(
        (_) => json([
          {
            'plan': {
              'id': 'p2',
              'patient_name': 'سارة',
              'dietitian_name': 'د',
              'duration_days': 7,
            },
            'total': 73,
          },
          {'plan': null, 'total': 73},
        ]),
      );

      final page = await PlanRepository(fake.client).fetchPlansPage(
        query: ' ساره ',
        patientId: 'pt1',
        page: 2,
        pageSize: 20,
      );

      final request = fake.requests.single;
      expect(request.url.path, '/rest/v1/rpc/list_plans');
      expect(jsonDecode(request.body), {
        'query': 'ساره',
        'patient': 'pt1',
        'page': 2,
        'page_size': 20,
      });
      expect([for (final p in page.items) p.id], ['p2']);
      expect(page.total, 73);
      expect(page.hasMoreAfter(60), isTrue);
      expect(page.hasMoreAfter(73), isFalse);
    });

    test('a page past the end is empty with no total', () async {
      final fake = fakeSupabase((_) => json(<Object>[]));
      final page = await PlanRepository(fake.client).fetchPlansPage(page: 9);
      expect(page.items, isEmpty);
      expect(page.total, 0);
    });
  });

  test('attached ids skip rows without one instead of crashing', () async {
    final fake = fakeSupabase((request) {
      if (request.url.path.endsWith('plan_drinks')) {
        return json([
          {'drink_id': 'd1'},
          {'drink_id': null},
          <String, Object?>{},
        ]);
      }
      return json([
        {'food_list_id': 'f1'},
        {'food_list_id': null},
      ]);
    });
    final repository = PlanRepository(fake.client);

    expect(await repository.fetchPlanDrinkIds('p1'), ['d1']);
    expect(await repository.fetchPlanFoodListIds('p1'), ['f1']);
  });

  group('createPlan', () {
    const plan = Plan(
      id: '',
      patientName: 'سارة',
      dietitianName: 'د',
      durationDays: 3,
    );

    test('seeds one day per day of the plan', () async {
      final fake = fakeSupabase((r) {
        if (r.url.path.endsWith('/plans')) {
          return json({'id': 'p1', 'duration_days': 3});
        }
        return json(null, status: 201);
      });

      final created = await PlanRepository(fake.client).createPlan(plan);

      expect(created.id, 'p1');
      final days = fake.requests[1];
      expect(days.url.path, '/rest/v1/plan_days');
      expect(jsonDecode(days.body), [
        {'plan_id': 'p1', 'day_number': 1},
        {'plan_id': 'p1', 'day_number': 2},
        {'plan_id': 'p1', 'day_number': 3},
      ]);
    });

    test('removes the plan again when its days cannot be added', () async {
      final fake = fakeSupabase((r) {
        if (r.url.path.endsWith('/plans') && r.method == 'POST') {
          return json({'id': 'p1', 'duration_days': 3});
        }
        if (r.url.path.endsWith('/plan_days')) {
          return json({'code': '23514', 'message': 'check'}, status: 400);
        }
        return json(null, status: 204);
      });

      await expectLater(
        PlanRepository(fake.client).createPlan(plan),
        throwsA(isA<PostgrestException>()),
      );

      final undo = fake.requests.last;
      expect(undo.method, 'DELETE');
      expect(undo.url.path, '/rest/v1/plans');
      expect(undo.url.queryParameters['id'], 'eq.p1');
    });

    test('the days failure is what the caller sees even when removing the '
        'plan fails too', () async {
      final fake = fakeSupabase((r) {
        if (r.url.path.endsWith('/plans') && r.method == 'POST') {
          return json({'id': 'p1', 'duration_days': 3});
        }
        return json({'code': 'days', 'message': 'no'}, status: 400);
      });

      await expectLater(
        PlanRepository(fake.client).createPlan(plan),
        throwsA(
          isA<PostgrestException>().having((e) => e.code, 'code', 'days'),
        ),
      );
      expect(fake.requests, hasLength(3));
    });
  });

  group('fetchBlocksForDay', () {
    test('no blocks on a database before day_meals', () async {
      final fake = fakeSupabase(
        (_) => json({
          'code': 'PGRST205',
          'message': 'Could not find the table',
        }, status: 404),
      );

      expect(
        await PlanRepository(fake.client).fetchBlocksForDay('d1'),
        isEmpty,
      );
    });

    test('any other failure is not shown as a day with no meals', () async {
      final fake = fakeSupabase(
        (_) => json({
          'code': 'subscription_expired',
          'message': 'انتهى الاشتراك',
        }, status: 402),
      );

      await expectLater(
        PlanRepository(fake.client).fetchBlocksForDay('d1'),
        throwsA(isA<PostgrestException>()),
      );
    });
  });

  group('plan style and portions', () {
    test('updatePlanStyle writes plan_style and reads the plan back', () async {
      final fake = fakeSupabase(
        (_) => json({
          'id': 'p1',
          'patient_name': 'سارة',
          'dietitian_name': 'د',
          'plan_style': 'mixed',
        }),
      );

      final plan = await PlanRepository(
        fake.client,
      ).updatePlanStyle('p1', PlanStyle.mixed);

      final r = fake.requests.single;
      expect(r.method, 'PATCH');
      expect(r.url.path, '/rest/v1/plans');
      expect(r.url.queryParameters['id'], 'eq.p1');
      expect(jsonDecode(r.body), {'plan_style': 'mixed'});
      expect(plan.style, PlanStyle.mixed);
    });

    test('updateFoodItem saves the portion in place, a cleared note '
        'included', () async {
      final item = MealFoodItem.fromGroup(
        ExchangeGroup.fruit,
        id: 'fi1',
        planDayId: 'd1',
        mealType: MealType.snack,
        portions: 1.5,
        sortOrder: 3,
      );
      final fake = fakeSupabase(
        (_) => json({...item.toInsertMap(), 'id': 'fi1', 'name': null}),
      );

      final saved = await PlanRepository(fake.client).updateFoodItem(item);

      final r = fake.requests.single;
      expect(r.method, 'PATCH');
      expect(r.url.path, '/rest/v1/meal_food_items');
      expect(r.url.queryParameters['id'], 'eq.fi1');
      final body = jsonDecode(r.body) as Map<String, dynamic>;
      expect(body['exchange_group'], 'fruit');
      expect(body['portions'], 1.5);
      expect(body.containsKey('note'), isTrue);
      expect(body['note'], isNull);
      expect(saved.exchangeGroup, ExchangeGroup.fruit);
      expect(saved.name, isNull);
    });
  });

  group('setPlanDrinks', () {
    test('adds the new set first, then removes only the drinks outside '
        'it', () async {
      final fake = fakeSupabase((_) => json(null, status: 201));

      await PlanRepository(fake.client).setPlanDrinks('p1', ['d1', 'd2', 'd1']);

      expect(fake.requests, hasLength(2));
      final add = fake.requests.first;
      expect(add.method, 'POST');
      expect(add.headers['Prefer'], contains('resolution=ignore-duplicates'));
      expect(jsonDecode(add.body), [
        {'plan_id': 'p1', 'drink_id': 'd1'},
        {'plan_id': 'p1', 'drink_id': 'd2'},
      ]);
      final remove = fake.requests.last;
      expect(remove.method, 'DELETE');
      expect(remove.url.queryParameters['plan_id'], 'eq.p1');
      expect(remove.url.queryParameters['drink_id'], 'not.in.("d1","d2")');
    });

    test('a failed save keeps the drinks the plan had', () async {
      final fake = fakeSupabase(
        (_) => json({'code': '23503', 'message': 'fk'}, status: 409),
      );

      await expectLater(
        PlanRepository(fake.client).setPlanDrinks('p1', ['gone']),
        throwsA(isA<PostgrestException>()),
      );
      expect([for (final r in fake.requests) r.method], ['POST']);
    });

    test('an empty set removes them all', () async {
      final fake = fakeSupabase((_) => json(null, status: 204));

      await PlanRepository(fake.client).setPlanDrinks('p1', const []);

      final remove = fake.requests.single;
      expect(remove.method, 'DELETE');
      expect(remove.url.queryParameters, {'plan_id': 'eq.p1'});
    });
  });

  test('fetchPlans loads every plan past the row cap, newest first', () async {
    final fake = fakeSupabase(
      (r) => pagedRows(r, [
        for (var i = 0; i < 1001; i++) {'id': 'p$i'},
      ]),
    );

    final plans = await PlanRepository(fake.client).fetchPlans();

    expect(plans, hasLength(1001));
    expect(
      fake.requests.first.url.queryParameters['order'],
      'created_at.desc.nullslast,id.desc.nullslast',
    );
  });
}
