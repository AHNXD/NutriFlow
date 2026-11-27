// In-memory stand-ins for the Supabase-backed services, with realistic
// Arabic sample data, so screens can be rendered and screenshotted without
// a network or a real database. Each fake can be made slow (to show loading
// states) or failing (to show error states).

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/day_meal.dart';
import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/core/models/food_list_item.dart';
import 'package:nutri_flow/core/models/helper_drink.dart';
import 'package:nutri_flow/core/models/ingredient.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/measurement_field.dart';
import 'package:nutri_flow/core/models/measurement_kind.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/core/models/patient_measurement.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_day.dart';
import 'package:nutri_flow/core/models/plan_meal.dart';
import 'package:nutri_flow/core/models/plan_style.dart';
import 'package:nutri_flow/core/models/plan_supplement.dart';
import 'package:nutri_flow/core/models/recipe.dart';
import 'package:nutri_flow/core/models/supplement.dart';
import 'package:nutri_flow/core/models/tip.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/core/text/fold.dart';
import 'package:nutri_flow/data/providers/dietitian_profile_providers.dart';
import 'package:nutri_flow/data/providers/drink_supplement_providers.dart';
import 'package:nutri_flow/data/providers/exchange_food_providers.dart';
import 'package:nutri_flow/data/providers/food_list_providers.dart';
import 'package:nutri_flow/data/providers/patient_providers.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/data/providers/recipe_providers.dart';
import 'package:nutri_flow/data/providers/tips_providers.dart';
import 'package:nutri_flow/data/repositories/dietitian_profile_repository.dart';
import 'package:nutri_flow/data/repositories/drink_supplement_repository.dart';
import 'package:nutri_flow/data/repositories/exchange_food_repository.dart';
import 'package:nutri_flow/data/repositories/food_list_repository.dart';
import 'package:nutri_flow/data/repositories/list_page.dart';
import 'package:nutri_flow/data/repositories/patient_list_entry.dart';
import 'package:nutri_flow/data/repositories/patient_repository.dart';
import 'package:nutri_flow/data/repositories/plan_repository.dart';
import 'package:nutri_flow/data/repositories/recipe_repository.dart';
import 'package:nutri_flow/data/repositories/tips_repository.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_preview_providers.dart';
import 'package:nutri_flow/services/admin_service.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/services/pdf_export_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fake_admin.dart';
import 'fake_auth.dart';

export 'fake_admin.dart';
export 'fake_auth.dart';

/// A client that is never called — every fake overrides the methods that
/// would use it.
final _unusedClient = SupabaseClient(
  'http://localhost',
  'test-key',
  authOptions: const AuthClientOptions(autoRefreshToken: false),
);

/// How the fakes behave for one rendering.

/// The fixtures were written as of 12 November 2026. Their dates are
/// anchored to the real today with the same offsets, so a plan written as
/// "running" is running whatever day the suite runs (with fixed dates the
/// suite started failing once those plans ended).
final DateTime fixtureToday = () {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}();

/// The fixture date written as [month]/[day] 2026, moved to the same
/// distance from [fixtureToday] as it had from 12 November 2026.
DateTime fixtureDay(int month, int day) => fixtureToday.subtract(
  Duration(
    days: DateTime(2026, 11, 12).difference(DateTime(2026, month, day)).inDays,
  ),
);

class FakeBehaviour {
  const FakeBehaviour({
    this.latency = Duration.zero,
    this.fail = false,
    this.empty = false,
    this.pdfLatency = Duration.zero,
    this.pdfFails = false,
    this.pdfUnavailable = false,
    this.noRecipes = false,
    this.noDrinks = false,
    this.noExchangeFoods = false,
    this.noSupplements = false,
    this.noFoodList = false,
    this.noTips = false,
    this.noMessages = false,
    this.noProfile = false,
    this.hang = false,
    this.noPatients = false,
    this.noPlans = false,
    this.noPublicFoods = false,
    this.planStyle = PlanStyle.recipes,
  });

  /// The sample plan's style. Portions and mixed also give day 1 group
  /// portions (portions: in place of its dishes).
  final PlanStyle planStyle;

  /// Every bank, list and record starts empty: the first-use state of
  /// every screen at once.
  static const nothing = FakeBehaviour(
    empty: true,
    noRecipes: true,
    noDrinks: true,
    noExchangeFoods: true,
    noSupplements: true,
    noFoodList: true,
    noTips: true,
    noMessages: true,
    noProfile: true,
    noPatients: true,
    noPlans: true,
    noPublicFoods: true,
  );

  /// Every read (and the PDF) never answers: the loading state, held for
  /// as long as the test looks. No timer is left pending.
  final bool hang;

  /// No patient records yet.
  final bool noPatients;

  /// No plans yet.
  final bool noPlans;

  /// No other dietitian has shared a food.
  final bool noPublicFoods;

  /// No dietitian profile has been saved yet (first use of the settings).
  final bool noProfile;

  /// The tips bank starts empty (shows its first-use state).
  final bool noTips;

  /// The motivational-messages bank starts empty (shows its first-use state).
  final bool noMessages;

  /// The allowed/forbidden bank starts empty (shows its first-use state).
  final bool noFoodList;

  /// The supplements bank starts empty (shows its first-use state).
  final bool noSupplements;

  /// The exchange bank starts empty (shows its first-use state).
  final bool noExchangeFoods;

  /// The helper-drinks bank starts empty (shows its first-use state).
  final bool noDrinks;

  /// The recipe bank starts empty (shows its first-use state).
  final bool noRecipes;

  /// Delay before the PDF is ready (shows the preview's preparing state).
  final Duration pdfLatency;

  /// The PDF service answers with an error.
  final bool pdfFails;

  /// The app was built without a PDF service.
  final bool pdfUnavailable;

  /// Delay before every read resolves (shows the loading state).
  final Duration latency;

  /// Every read throws a network error (shows the error state).
  final bool fail;

  /// The plan has no meals, no drinks, no supplements, no lists.
  final bool empty;

  Future<void> gate() async {
    if (hang) await Completer<void>().future;
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (fail) throw const _FakeOffline();
  }
}

class _FakeOffline implements Exception {
  const _FakeOffline();
  @override
  String toString() => 'SocketException: Failed host lookup';
}

const samplePlanId = 'plan-1';

final sampleRecipes = <Recipe>[
  const Recipe(
    id: 'r1',
    name: 'بيض مسلوق مع خبز أسمر',
    mealType: MealType.breakfast,
    ingredients: [
      Ingredient(item: 'بيض', amount: '2', unit: 'حبة'),
      Ingredient(item: 'خبز أسمر', amount: '1', unit: 'شريحة'),
      Ingredient(item: 'خيار', amount: '1', unit: 'حبة'),
    ],
    steps: ['يُسلق البيض 8 دقائق.', 'يُقدَّم مع الخبز والخيار.'],
  ),
  const Recipe(
    id: 'r2',
    name: 'شوفان بالحليب واللوز',
    mealType: MealType.breakfast,
  ),
  const Recipe(
    id: 'r3',
    name: 'صدر دجاج مشوي مع أرز بني',
    mealType: MealType.lunch,
  ),
  const Recipe(
    id: 'r4',
    name: 'سمك فيليه بالفرن مع خضار',
    mealType: MealType.lunch,
  ),
  const Recipe(id: 'r5', name: 'سلطة تبولة', mealType: MealType.salad),
  const Recipe(id: 'r6', name: 'سلطة يونانية', mealType: MealType.salad),
  const Recipe(id: 'r7', name: 'تفاحة و10 حبات لوز', mealType: MealType.snack),
  const Recipe(id: 'r8', name: 'لبن زبادي مع خيار', mealType: MealType.dinner),
  const Recipe(id: 'r9', name: 'شوربة عدس', mealType: MealType.dinner),
];

final sampleMessages = <MotivationalMessage>[
  const MotivationalMessage(id: 'm1', text: 'كل خطوة صغيرة تقرّبك من هدفك.'),
  const MotivationalMessage(id: 'm2', text: 'اشرب كوب ماء قبل كل وجبة.'),
  const MotivationalMessage(id: 'm3', text: 'الاستمرار أهم من الكمال.'),
];

final sampleTips = <Tip>[
  const Tip(
    id: 't1',
    text: 'نوم سبع ساعات يساعد على ضبط الشهية.',
    category: TipCategory.hunger,
  ),
  const Tip(
    id: 't2',
    text: 'وزّعي شرب الماء على اليوم كله.',
    category: TipCategory.hydration,
  ),
];

final sampleDrinks = <HelperDrink>[
  const HelperDrink(
    id: 'd1',
    name: 'ماء بالليمون والنعناع',
    timing: 'صباحًا على الريق',
  ),
  const HelperDrink(id: 'd2', name: 'شاي أخضر', timing: 'بعد الغداء بساعة'),
  const HelperDrink(id: 'd3', name: 'يانسون دافئ', timing: 'قبل النوم'),
];

final sampleExchangeFoods = <ExchangeFood>[
  const ExchangeFood(
    id: 'x1',
    name: 'خبز عربي',
    householdMeasure: 'نصف رغيف',
    grams: 60,
    allocations: [ExchangeAllocation(group: ExchangeGroup.starch, count: 2)],
  ),
  const ExchangeFood(
    id: 'x2',
    name: 'أرز مطبوخ',
    householdMeasure: 'ثلث كوب',
    grams: 50,
    allocations: [ExchangeAllocation(group: ExchangeGroup.starch, count: 1)],
  ),
  const ExchangeFood(
    id: 'x3',
    name: 'حليب خالي الدسم',
    householdMeasure: 'كوب',
    grams: 240,
    allocations: [ExchangeAllocation(group: ExchangeGroup.milk, count: 1)],
  ),
  const ExchangeFood(
    id: 'x4',
    name: 'تفاحة',
    householdMeasure: 'حبة صغيرة',
    grams: 120,
    allocations: [ExchangeAllocation(group: ExchangeGroup.fruit, count: 1)],
  ),
  const ExchangeFood(
    id: 'x5',
    name: 'صدر دجاج',
    householdMeasure: 'قطعة بحجم كف اليد',
    grams: 90,
    allocations: [
      ExchangeAllocation(group: ExchangeGroup.meat, count: 3),
      ExchangeAllocation(group: ExchangeGroup.fat, count: 0.5),
    ],
    notes: 'مشوي أو مسلوق، بلا جلد.',
  ),
];

final sampleSupplements = <Supplement>[
  const Supplement(
    id: 's1',
    name: 'فيتامين د',
    defaultDose: '1000 وحدة',
    defaultTiming: 'بعد الفطور',
  ),
  const Supplement(
    id: 's2',
    name: 'أوميغا 3',
    defaultDose: 'كبسولة',
    defaultTiming: 'مع الغداء',
  ),
  const Supplement(
    id: 's3',
    name: 'مغنيسيوم',
    defaultDose: '200 ملغ',
    defaultTiming: 'قبل النوم',
  ),
];

final sampleFoodList = <FoodListItem>[
  const FoodListItem(
    id: 'f1',
    listType: FoodListType.allowed,
    category: 'نشويات',
    item: 'خبز أسمر',
  ),
  const FoodListItem(
    id: 'f2',
    listType: FoodListType.allowed,
    category: 'نشويات',
    item: 'شوفان',
  ),
  const FoodListItem(
    id: 'f3',
    listType: FoodListType.allowed,
    category: 'خضار',
    item: 'كل الخضار الورقية',
  ),
  const FoodListItem(
    id: 'f4',
    listType: FoodListType.forbidden,
    category: 'سكريات',
    item: 'المشروبات الغازية',
  ),
  const FoodListItem(
    id: 'f5',
    listType: FoodListType.forbidden,
    category: 'مقليات',
    item: 'البطاطا المقلية',
  ),
];

/// Page [page] of [all] as the paged RPCs answer: at most 100 a page, and
/// a page past the end is empty with no total.
ListPage<T> fakePage<T>(List<T> all, int page, int pageSize) {
  final size = pageSize.clamp(1, 100);
  final items = all.skip(max(page, 0) * size).take(size).toList();
  return ListPage(items, items.isEmpty ? 0 : all.length);
}

class FakePlanRepository extends PlanRepository {
  FakePlanRepository(this.behaviour) : super(_unusedClient) {
    _plans = [
      Plan(
        id: samplePlanId,
        patientName: 'سارة أحمد',
        dietitianName: 'د. لينا مراد',
        fastingHours: 16,
        createdAt: fixtureDay(11, 9),
        patientId: 'pt-sara',
        targetKcal: 1850,
        targetProteinG: 120,
        targetCarbG: 190,
        targetFatG: 60,
      ),
      Plan(
        id: 'plan-2',
        patientName: 'محمد خالد',
        dietitianName: 'د. لينا مراد',
        durationDays: 14,
        createdAt: fixtureDay(11, 4),
        patientId: 'pt-mohammed',
      ),
      Plan(
        id: 'plan-3',
        patientName: 'ليلى حسن',
        dietitianName: 'د. لينا مراد',
        fastingHours: 14,
        createdAt: fixtureDay(11, 1),
        patientId: 'pt-layla',
      ),
    ];
    if (behaviour.planStyle != PlanStyle.recipes) {
      _plans[0] = _copy(_plans[0], style: behaviour.planStyle);
    }
    if (behaviour.noPlans) _plans = [];
    for (var d = 1; d <= 7; d++) {
      final id = 'day-$d';
      _days.add(
        PlanDay(
          id: id,
          planId: samplePlanId,
          dayNumber: d,
          motivationalText: behaviour.empty || d > 3
              ? null
              : sampleMessages[(d - 1) % 3].text,
        ),
      );
      if (behaviour.empty || d > 3) continue;
      final picks = <(MealType, String?, String?)>[
        (MealType.breakfast, d == 1 ? 'r1' : 'r2', null),
        (MealType.lunch, d.isOdd ? 'r3' : 'r4', null),
        (MealType.salad, 'r5', null),
        (MealType.snack, 'r7', null),
        if (d != 3) (MealType.dinner, 'r9', null),
      ];
      for (final (i, (type, recipe, custom)) in picks.indexed) {
        _meals.add(
          PlanMeal(
            id: 'meal-$d-$i',
            planDayId: id,
            mealType: type,
            recipeId: recipe,
            customName: custom,
            customIngredients: d == 1 && type == MealType.lunch
                ? const [Ingredient(item: 'صدر دجاج', amount: '150', unit: 'غ')]
                : null,
          ),
        );
      }
    }
    if (!behaviour.empty && behaviour.planStyle != PlanStyle.recipes) {
      if (behaviour.planStyle == PlanStyle.portions) {
        _meals.removeWhere((m) => m.planDayId == 'day-1');
      }
      foodItems.addAll([
        MealFoodItem.fromGroup(
          ExchangeGroup.starch,
          id: 'fg1',
          planDayId: 'day-1',
          mealType: MealType.breakfast,
          portions: 2,
          sortOrder: 1,
          note: 'خبز أو شوفان',
        ),
        MealFoodItem.fromGroup(
          ExchangeGroup.milk,
          id: 'fg2',
          planDayId: 'day-1',
          mealType: MealType.breakfast,
          portions: 1,
          sortOrder: 2,
        ),
        MealFoodItem.fromGroup(
          ExchangeGroup.meat,
          id: 'fg3',
          planDayId: 'day-1',
          mealType: MealType.lunch,
          portions: 3,
          sortOrder: 1,
        ),
      ]);
    }
    if (!behaviour.empty) {
      _drinkIds.addAll(['d1', 'd2']);
      _foodIds.addAll(['f1', 'f2', 'f4']);
      _supps.addAll(const [
        PlanSupplement(
          id: 'ps1',
          planId: samplePlanId,
          supplementId: 's1',
          dose: '1000 وحدة',
          timing: 'بعد الفطور',
        ),
        PlanSupplement(
          id: 'ps2',
          planId: samplePlanId,
          supplementId: 's2',
          dose: 'كبسولة',
          timing: 'مع الغداء',
        ),
      ]);
    }
  }

  final FakeBehaviour behaviour;
  late List<Plan> _plans;
  final _days = <PlanDay>[];
  final _meals = <PlanMeal>[];
  final _drinkIds = <String>[];
  final _foodIds = <String>[];
  final _supps = <PlanSupplement>[];
  var _next = 100;

  /// The plans as stored now, newest first.
  List<Plan> get plans => List.unmodifiable(_plans);

  @override
  Future<List<Plan>> fetchPlans() async {
    await behaviour.gate();
    return List.of(_plans);
  }

  /// [fetchPlans], searched and paged as `list_plans` does.
  @override
  Future<ListPage<Plan>> fetchPlansPage({
    String query = '',
    String? patientId,
    int page = 0,
    int pageSize = 50,
  }) async {
    final all = await fetchPlans();
    return fakePage(
      [
        for (final p in all)
          if ((patientId == null || p.patientId == patientId) &&
              Fold.matches(p.patientName, query))
            p,
      ],
      page,
      pageSize,
    );
  }

  @override
  Future<Plan> fetchPlanById(String id) async {
    await behaviour.gate();
    return _plans.firstWhere((p) => p.id == id);
  }

  @override
  Future<Plan> createPlan(Plan plan) async {
    final created = Plan(
      id: 'plan-${_next++}',
      patientName: plan.patientName,
      dietitianName: plan.dietitianName,
      durationDays: plan.durationDays,
      fastingHours: plan.fastingHours,
      fastingNotes: plan.fastingNotes,
      generalNotes: plan.generalNotes,
      theme: plan.theme,
      pdfLayout: plan.pdfLayout,
      logoWatermark: plan.logoWatermark,
      createdAt: fixtureToday,
      patientId: plan.patientId,
      targetKcal: plan.targetKcal,
      targetProteinG: plan.targetProteinG,
      targetCarbG: plan.targetCarbG,
      targetFatG: plan.targetFatG,
      style: plan.style,
    );
    _plans.insert(0, created);
    return created;
  }

  @override
  Future<void> deletePlan(String id) async =>
      _plans.removeWhere((p) => p.id == id);

  Plan _replace(String id, Plan Function(Plan) f) {
    final i = _plans.indexWhere((p) => p.id == id);
    return _plans[i] = f(_plans[i]);
  }

  Plan _copy(
    Plan p, {
    String? theme,
    String? layout,
    bool? watermark,
    bool? measurements,
    String? closing,
    bool clearClosing = false,
    PlanStyle? style,
  }) => Plan(
    id: p.id,
    patientName: p.patientName,
    dietitianName: p.dietitianName,
    durationDays: p.durationDays,
    fastingHours: p.fastingHours,
    fastingNotes: p.fastingNotes,
    generalNotes: p.generalNotes,
    theme: theme ?? p.theme,
    pdfLayout: layout ?? p.pdfLayout,
    logoWatermark: watermark ?? p.logoWatermark,
    pdfMeasurements: measurements ?? p.pdfMeasurements,
    closingMessage: clearClosing ? null : closing ?? p.closingMessage,
    createdAt: p.createdAt,
    patientId: p.patientId,
    targetKcal: p.targetKcal,
    targetProteinG: p.targetProteinG,
    targetCarbG: p.targetCarbG,
    targetFatG: p.targetFatG,
    style: style ?? p.style,
  );

  /// Replaces a stored plan (a test giving the sample plan a style).
  void putPlan(Plan plan) => _replace(plan.id, (_) => plan);

  @override
  Future<Plan> updatePlanStyle(String planId, PlanStyle style) async =>
      _replace(planId, (p) => _copy(p, style: style));

  /// Every PDF style write, in order (tests check Generate saves once).
  final pdfStyleWrites =
      <
        ({
          String planId,
          String layout,
          String theme,
          bool watermark,
          bool measurements,
        })
      >[];

  @override
  Future<Plan> updatePdfStyle(
    String planId, {
    required String layout,
    required String theme,
    required bool logoWatermark,
    required bool measurements,
  }) async {
    await behaviour.gate();
    pdfStyleWrites.add((
      planId: planId,
      layout: layout,
      theme: theme,
      watermark: logoWatermark,
      measurements: measurements,
    ));
    return _replace(
      planId,
      (p) => _copy(
        p,
        theme: theme,
        layout: layout,
        watermark: logoWatermark,
        measurements: measurements,
      ),
    );
  }

  @override
  Future<Plan> updateClosingMessage(String planId, String? message) async =>
      _replace(
        planId,
        (p) => _copy(p, closing: message, clearClosing: message == null),
      );

  @override
  Future<List<PlanDay>> fetchPlanDays(String planId) async {
    await behaviour.gate();
    return _days.where((d) => d.planId == planId).toList();
  }

  /// As the database's embed: each day with its dishes, foods and blocks.
  /// Built from the stores directly, so a test counting the per-day reads
  /// sees only the ones the app makes.
  @override
  Future<List<PlanDay>> fetchPlanDaysWithContent(String planId) async {
    await behaviour.gate();
    return [
      for (final d in _days)
        if (d.planId == planId)
          d.copyWith(
            meals: [
              for (final m in _meals)
                if (m.planDayId == d.id) m,
            ],
            foods: [
              for (final f in foodItems)
                if (f.planDayId == d.id) f,
            ],
            blocks: [..._blocksOf(d.id)]
              ..sort((a, b) => a.position.compareTo(b.position)),
          ),
    ];
  }

  @override
  Future<void> updatePlanDayMotivationalText(String dayId, String? text) async {
    final i = _days.indexWhere((d) => d.id == dayId);
    final d = _days[i];
    _days[i] = PlanDay(
      id: d.id,
      planId: d.planId,
      dayNumber: d.dayNumber,
      motivationalText: text,
    );
  }

  final foodItems = <MealFoodItem>[];

  @override
  Future<List<MealFoodItem>> fetchFoodsForDay(String planDayId) async => [
    for (final f in foodItems)
      if (f.planDayId == planDayId) f,
  ];

  @override
  Future<MealFoodItem> createFoodItem(MealFoodItem item) async {
    final saved = item.copyWith(id: 'fi${_next++}');
    foodItems.add(saved);
    return saved;
  }

  @override
  Future<MealFoodItem> updateFoodItem(MealFoodItem item) async {
    final i = foodItems.indexWhere((f) => f.id == item.id);
    if (i < 0) throw StateError('no such food item');
    return foodItems[i] = item;
  }

  @override
  Future<void> deleteFoodItem(String id) async =>
      foodItems.removeWhere((f) => f.id == id);

  @override
  Future<List<PlanMeal>> fetchMealsForDay(String planDayId) async =>
      _meals.where((m) => m.planDayId == planDayId).toList();

  @override
  Future<PlanMeal> createMeal(PlanMeal meal) async {
    final created = PlanMeal(
      id: 'meal-${_next++}',
      planDayId: meal.planDayId,
      mealType: meal.mealType,
      recipeId: meal.recipeId,
      customName: meal.customName,
      customIngredients: meal.customIngredients,
      customSteps: meal.customSteps,
      customImageUrl: meal.customImageUrl,
      sortOrder: meal.sortOrder,
      dayMealId: meal.dayMealId,
    );
    _meals.add(created);
    return created;
  }

  /// Blocks per day, seeded with the defaults on first read (as the
  /// database trigger does).
  final blocks = <String, List<DayMeal>>{};
  final blockCalls = <String>[];

  List<DayMeal> _blocksOf(String dayId) => blocks.putIfAbsent(
    dayId,
    () => [
      for (final (i, t) in defaultDayMealTypes.indexed)
        DayMeal(id: 'b-$dayId-$i', planDayId: dayId, mealType: t, position: i),
    ],
  );

  @override
  Future<List<DayMeal>> fetchBlocksForDay(String planDayId) async =>
      [..._blocksOf(planDayId)]
        ..sort((a, b) => a.position.compareTo(b.position));

  @override
  Future<DayMeal> createBlock(DayMeal block) async {
    final list = _blocksOf(block.planDayId);
    final created = DayMeal(
      id: 'b-${block.planDayId}-new${_next++}',
      planDayId: block.planDayId,
      mealType: block.mealType,
      title: block.title,
      position: block.position,
    );
    list.add(created);
    blockCalls.add('create:${block.mealType.value}');
    return created;
  }

  @override
  Future<void> renameBlock(String id, String? title) async {
    for (final list in blocks.values) {
      final i = list.indexWhere((b) => b.id == id);
      if (i >= 0) list[i] = list[i].copyWith(title: () => title);
    }
    blockCalls.add('rename:$id:$title');
  }

  @override
  Future<void> deleteBlock(String id) async {
    for (final list in blocks.values) {
      list.removeWhere((b) => b.id == id);
    }
    _meals.removeWhere((m) => m.dayMealId == id);
    foodItems.removeWhere((f) => f.dayMealId == id);
    blockCalls.add('delete:$id');
  }

  @override
  Future<void> setBlockOrder(String planDayId, List<String> ids) async {
    final list = _blocksOf(planDayId);
    for (var i = 0; i < list.length; i++) {
      list[i] = list[i].copyWith(position: ids.indexOf(list[i].id));
    }
    blockCalls.add('order:$planDayId:${ids.length}');
  }

  @override
  Future<void> applyOrderToAllDays(String planDayId) async {
    blockCalls.add('apply:$planDayId');
  }

  @override
  Future<PlanMeal> updateMeal(PlanMeal meal) async {
    _meals[_meals.indexWhere((m) => m.id == meal.id)] = meal;
    return meal;
  }

  @override
  Future<void> deleteMeal(String id) async =>
      _meals.removeWhere((m) => m.id == id);

  @override
  Future<List<String>> fetchPlanDrinkIds(String planId) async =>
      List.of(_drinkIds);

  @override
  Future<void> setPlanDrinks(String planId, List<String> drinkIds) async {
    _drinkIds
      ..clear()
      ..addAll(drinkIds);
  }

  @override
  Future<List<String>> fetchPlanFoodListIds(String planId) async =>
      List.of(_foodIds);

  @override
  Future<void> setPlanFoodLists(
    String planId,
    List<String> keepIds,
    List<String> removeIds,
  ) async {
    _foodIds
      ..removeWhere(removeIds.contains)
      ..addAll(keepIds.where((id) => !_foodIds.contains(id)));
  }

  @override
  Future<List<PlanSupplement>> fetchPlanSupplements(String planId) async =>
      List.of(_supps);

  @override
  Future<PlanSupplement> createPlanSupplement(PlanSupplement s) async {
    final created = PlanSupplement(
      id: 'ps-${_next++}',
      planId: s.planId,
      supplementId: s.supplementId,
      dose: s.dose,
      timing: s.timing,
      notes: s.notes,
    );
    _supps.add(created);
    return created;
  }

  @override
  Future<PlanSupplement> updatePlanSupplement(PlanSupplement s) async {
    _supps[_supps.indexWhere((x) => x.id == s.id)] = s;
    return s;
  }

  @override
  Future<void> deletePlanSupplement(String id) async =>
      _supps.removeWhere((s) => s.id == id);
}

class FakeRecipeRepository extends RecipeRepository {
  FakeRecipeRepository(this.behaviour) : super(_unusedClient);
  final FakeBehaviour behaviour;
  late final List<Recipe> _items = behaviour.noRecipes
      ? <Recipe>[]
      : List.of(sampleRecipes);

  @override
  Future<List<Recipe>> fetchAll() async {
    await behaviour.gate();
    return List.of(_items);
  }

  @override
  Future<Recipe> create(Recipe recipe) async {
    final created = Recipe(
      id: 'r${_items.length + 100}',
      name: recipe.name,
      mealType: recipe.mealType,
      ingredients: recipe.ingredients,
      steps: recipe.steps,
      tip: recipe.tip,
      tags: recipe.tags,
    );
    _items.add(created);
    return created;
  }

  @override
  Future<Recipe> update(Recipe recipe) async {
    _items[_items.indexWhere((r) => r.id == recipe.id)] = recipe;
    return recipe;
  }

  @override
  Future<void> delete(String id) async => _items.removeWhere((r) => r.id == id);
}

class FakeTipsRepository extends TipsRepository {
  FakeTipsRepository(this.behaviour) : super(_unusedClient);
  final FakeBehaviour behaviour;
  late final List<Tip> _tips = behaviour.noTips ? <Tip>[] : List.of(sampleTips);
  late final List<MotivationalMessage> _messages = behaviour.noMessages
      ? <MotivationalMessage>[]
      : List.of(sampleMessages);

  @override
  Future<List<Tip>> fetchTips() async {
    await behaviour.gate();
    return List.of(_tips);
  }

  @override
  Future<Tip> createTip(Tip tip) async {
    final created = Tip(
      id: 't${_tips.length + 100}',
      text: tip.text,
      category: tip.category,
    );
    _tips.insert(0, created);
    return created;
  }

  @override
  Future<Tip> updateTip(Tip tip) async {
    _tips[_tips.indexWhere((t) => t.id == tip.id)] = tip;
    return tip;
  }

  @override
  Future<void> deleteTip(String id) async =>
      _tips.removeWhere((t) => t.id == id);

  @override
  Future<List<MotivationalMessage>> fetchMotivationalMessages() async {
    await behaviour.gate();
    return List.of(_messages);
  }

  @override
  Future<MotivationalMessage> createMotivationalMessage(
    MotivationalMessage m,
  ) async {
    final created = MotivationalMessage(
      id: 'm${_messages.length + 100}',
      text: m.text,
    );
    _messages.insert(0, created);
    return created;
  }

  @override
  Future<MotivationalMessage> updateMotivationalMessage(
    MotivationalMessage m,
  ) async {
    _messages[_messages.indexWhere((x) => x.id == m.id)] = m;
    return m;
  }

  @override
  Future<void> deleteMotivationalMessage(String id) async =>
      _messages.removeWhere((x) => x.id == id);
}

class FakeDrinkRepository extends HelperDrinkRepository {
  FakeDrinkRepository(this.behaviour) : super(_unusedClient);
  final FakeBehaviour behaviour;
  late final List<HelperDrink> _items = behaviour.noDrinks
      ? <HelperDrink>[]
      : List.of(sampleDrinks);

  @override
  Future<List<HelperDrink>> fetchAll() async {
    await behaviour.gate();
    return List.of(_items);
  }

  @override
  Future<HelperDrink> create(HelperDrink drink) async {
    final created = HelperDrink(
      id: 'd${_items.length + 100}',
      name: drink.name,
      ingredients: drink.ingredients,
      steps: drink.steps,
      timing: drink.timing,
    );
    _items.insert(0, created);
    return created;
  }

  @override
  Future<HelperDrink> update(HelperDrink drink) async {
    _items[_items.indexWhere((d) => d.id == drink.id)] = drink;
    return drink;
  }

  @override
  Future<void> delete(String id) async => _items.removeWhere((d) => d.id == id);
}

class FakeExchangeFoodRepository extends ExchangeFoodRepository {
  FakeExchangeFoodRepository(this.behaviour) : super(_unusedClient);
  final FakeBehaviour behaviour;
  late final List<ExchangeFood> _items = behaviour.noExchangeFoods
      ? <ExchangeFood>[]
      : List.of(sampleExchangeFoods);

  @override
  Future<List<ExchangeFood>> fetchAll() async {
    await behaviour.gate();
    return List.of(_items);
  }

  @override
  Future<ExchangeFood> create(ExchangeFood food) async {
    final created = ExchangeFood(
      id: 'x${_items.length + 100}',
      name: food.name,
      householdMeasure: food.householdMeasure,
      grams: food.grams,
      allocations: food.allocations,
      notes: food.notes,
      createdAt: fixtureToday,
      visibility: food.visibility,
    );
    _items.insert(0, created);
    return created;
  }

  @override
  Future<ExchangeFood> update(ExchangeFood food) async {
    _items[_items.indexWhere((x) => x.id == food.id)] = food;
    return food;
  }

  @override
  Future<void> delete(String id) async => _items.removeWhere((x) => x.id == id);

  /// Other dietitians' public foods.
  late final publicItems = [
    const ExchangeFood(
      id: 'pub1',
      name: 'منقوشة زعتر',
      householdMeasure: 'نصف رغيف',
      allocations: [
        ExchangeAllocation(group: ExchangeGroup.starch, count: 2),
        ExchangeAllocation(group: ExchangeGroup.fat, count: 1),
      ],
      visibility: FoodVisibility.public,
      ownerName: 'د. عمر حداد',
      isMine: false,
    ),
    const ExchangeFood(
      id: 'pub2',
      name: 'فول مدمس',
      householdMeasure: 'نصف كوب',
      allocations: [
        ExchangeAllocation(group: ExchangeGroup.starch, count: 1),
        ExchangeAllocation(group: ExchangeGroup.meat, count: 1),
      ],
      visibility: FoodVisibility.public,
      ownerName: 'رنا سليمان',
      isMine: false,
    ),
  ];
  final searches = <String>[];
  final saved = <String>[];

  @override
  Future<FoodPage> search({
    FoodScope scope = FoodScope.public,
    String query = '',
    FoodSearchBy by = FoodSearchBy.food,
    int page = 0,
    int pageSize = 40,
    ExchangeGroup? group,
  }) async {
    await behaviour.gate();
    searches.add('${scope.name}:${by.name}:$query');
    final rows = [
      if (!behaviour.noPublicFoods)
        for (final f in publicItems)
          if ((query.isEmpty ||
                  (by == FoodSearchBy.food ? f.name : f.ownerName ?? '')
                      .contains(query)) &&
              (group == null || f.allocations.any((a) => a.group == group)))
            f,
    ];
    return FoodPage(rows, rows.length);
  }

  @override
  Future<String> saveToMyBank(String foodId) async {
    final src = publicItems.firstWhere((f) => f.id == foodId);
    final existing = _items.where((f) => f.sourceFoodId == foodId).firstOrNull;
    if (existing != null) return existing.id;
    saved.add(foodId);
    final copy = ExchangeFood(
      id: 'copy-$foodId',
      name: src.name,
      householdMeasure: src.householdMeasure,
      allocations: src.allocations,
      sourceFoodId: foodId,
    );
    _items.add(copy);
    return copy.id;
  }
}

class FakeSupplementRepository extends SupplementRepository {
  FakeSupplementRepository(this.behaviour) : super(_unusedClient);
  final FakeBehaviour behaviour;
  late final List<Supplement> _items = behaviour.noSupplements
      ? <Supplement>[]
      : List.of(sampleSupplements);

  @override
  Future<List<Supplement>> fetchAll() async {
    await behaviour.gate();
    return List.of(_items);
  }

  @override
  Future<Supplement> create(Supplement s) async {
    final created = Supplement(
      id: 's${_items.length + 100}',
      name: s.name,
      defaultDose: s.defaultDose,
      defaultTiming: s.defaultTiming,
      defaultNotes: s.defaultNotes,
    );
    _items.insert(0, created);
    return created;
  }

  @override
  Future<Supplement> update(Supplement s) async {
    _items[_items.indexWhere((x) => x.id == s.id)] = s;
    return s;
  }

  @override
  Future<void> delete(String id) async => _items.removeWhere((x) => x.id == id);
}

class FakeFoodListRepository extends FoodListRepository {
  FakeFoodListRepository(this.behaviour) : super(_unusedClient);
  final FakeBehaviour behaviour;
  late final List<FoodListItem> _items = behaviour.noFoodList
      ? <FoodListItem>[]
      : List.of(sampleFoodList);

  @override
  Future<List<FoodListItem>> fetchAll() async {
    await behaviour.gate();
    return List.of(_items);
  }

  @override
  Future<FoodListItem> create(FoodListItem item) async {
    final created = FoodListItem(
      id: 'f${_items.length + 100}',
      listType: item.listType,
      category: item.category,
      item: item.item,
    );
    _items.insert(0, created);
    return created;
  }

  @override
  Future<FoodListItem> update(FoodListItem item) async {
    _items[_items.indexWhere((x) => x.id == item.id)] = item;
    return item;
  }

  @override
  Future<void> delete(String id) async => _items.removeWhere((x) => x.id == id);
}

/// The signed-in dietitian's clinic profile, read only (the admin
/// manages it).
class FakeProfileRepository extends DietitianProfileRepository {
  FakeProfileRepository(this.behaviour, {DietitianProfile? profile})
    : _profile = behaviour.noProfile
          ? null
          : profile ??
                const DietitianProfile(
                  id: 'p1',
                  ownerId: 'u-diet',
                  name: 'د. لينا مراد',
                  clinicName: 'عيادة النخيل للتغذية',
                  phone: '+961 1 234 567',
                  email: 'info@nakheel.clinic',
                ),
      super(_unusedClient);
  final FakeBehaviour behaviour;
  final DietitianProfile? _profile;

  @override
  Future<DietitianProfile?> fetch() async {
    await behaviour.gate();
    return _profile;
  }
}

class FakePdfExportService extends PdfExportService {
  FakePdfExportService(this.behaviour);
  final FakeBehaviour behaviour;

  /// The plan of the last request (tests check what was sent).
  String? lastPlanId;

  /// How many PDFs were asked for.
  int calls = 0;

  @override
  Future<Uint8List> generatePlanPdf(
    String planId, {
    String? accessToken,
  }) async {
    lastPlanId = planId;
    calls++;
    if (behaviour.hang) await Completer<void>().future;
    if (behaviour.pdfLatency > Duration.zero) {
      await Future<void>.delayed(behaviour.pdfLatency);
    }
    if (behaviour.pdfUnavailable) throw PdfServiceNotConfiguredException();
    if (behaviour.pdfFails) throw const _FakeOffline();
    return Uint8List.fromList('%PDF-fake'.codeUnits);
  }
}

class FakePatientRepository extends PatientRepository {
  /// [plans] are what the paged list's plan summaries count; the sample
  /// plans when not given.
  FakePatientRepository(this.behaviour, {List<Plan> Function()? plans})
    : _plansOf = plans,
      super(_unusedClient);
  final FakeBehaviour behaviour;
  final List<Plan> Function()? _plansOf;
  late final List<Plan> _samplePlans = FakePlanRepository(behaviour).plans;
  var _next = 1;

  late final _patients = <Patient>[
    if (!behaviour.noPatients) ...[
      Patient(
        id: 'pt-sara',
        fullName: 'سارة أحمد',
        sex: PatientSex.female,
        birthDate: DateTime(1991, 3, 2),
        heightCm: 165,
        goal: PatientGoal.lose,
        notes: 'تفضّل الوجبات السريعة التحضير.',
      ),
      const Patient(
        id: 'pt-mohammed',
        fullName: 'محمد خالد',
        sex: PatientSex.male,
        goal: PatientGoal.gain,
      ),
      const Patient(
        id: 'pt-layla',
        fullName: 'ليلى حسن',
        sex: PatientSex.female,
      ),
    ],
  ];

  /// Sara's five weekly visits: weight and waist each time; her height
  /// on the first and third (so the latest height is older than the
  /// latest weight); hips, body fat and blood pressure on some; grip
  /// strength (a live field) on the last two, wrist (archived) on one.
  late final List<PatientMeasurement> _measurements = [
    if (!behaviour.noPatients)
      for (final (i, w) in [84.0, 83.2, 82.5, 81.9, 81.0].indexed)
        PatientMeasurement(
          id: 'm-$i',
          patientId: 'pt-sara',
          measuredOn: fixtureDay(10, 10).add(Duration(days: i * 7)),
          createdAt: fixtureDay(10, 10).add(Duration(days: i * 7, hours: 10)),
          values: {
            MeasurementKind.weight: w,
            MeasurementKind.waist: 92 - i.toDouble(),
            if (i == 0) MeasurementKind.height: 165,
            if (i == 2) MeasurementKind.height: 164.5,
            if (i == 0) MeasurementKind.targetWeight: 75,
            if (i.isEven) MeasurementKind.hip: 104 - i.toDouble(),
            if (i >= 3) MeasurementKind.bodyFat: 31.5 - i,
            if (i == 4) ...{
              MeasurementKind.systolic: 118,
              MeasurementKind.diastolic: 76,
            },
          },
          customValues: {
            if (i >= 3) sampleGripFieldId: 22.5 + i,
            if (i == 1) sampleWristFieldId: 16,
          },
          notes: i == 4 ? 'تحسّن ملحوظ في النوم.' : null,
        ),
  ];

  late final List<MeasurementField> _fields = [
    if (!behaviour.noPatients) ...[
      const MeasurementField(
        id: sampleGripFieldId,
        label: 'قوة القبضة',
        unit: 'كغ',
        minValue: 5,
        maxValue: 80,
      ),
      const MeasurementField(
        id: sampleWristFieldId,
        label: 'محيط المعصم',
        unit: 'سم',
        sortOrder: 1,
        archived: true,
      ),
    ],
  ];

  /// When each field's archived flag or range last changed
  /// (measurement_fields.rules_changed_at): the wrist field was archived
  /// after the visit that holds its value.
  late final Map<String, DateTime> _rulesChangedAt = {
    if (!behaviour.noPatients)
      sampleWristFieldId: fixtureDay(10, 10).add(const Duration(days: 30)),
  };

  /// The next measurement or field write fails with this, once (the
  /// database refusing a value, say).
  Exception? failNextWrite;

  /// As the database's check_measurement_custom_values trigger: a new or
  /// changed custom value needs a live field and its range. Undo of a
  /// delete ([restore]) puts back a value whose field changed after the
  /// entry was written.
  void _checkCustom(
    PatientMeasurement m, {
    PatientMeasurement? old,
    bool restore = false,
  }) {
    for (final MapEntry(:key, :value) in m.customValues.entries) {
      if (old != null && old.customValues[key] == value) continue;
      final f = _fields.where((x) => x.id == key).firstOrNull;
      if (f == null) {
        throw const MeasurementFailure(MeasurementFailureCode.rejected);
      }
      final changed = _rulesChangedAt[key];
      final written = m.createdAt;
      if (restore &&
          changed != null &&
          written != null &&
          written.isBefore(changed)) {
        continue;
      }
      if (f.archived ||
          (f.minValue != null && value < f.minValue!) ||
          (f.maxValue != null && value > f.maxValue!)) {
        throw const MeasurementFailure(MeasurementFailureCode.rejected);
      }
    }
  }

  void _maybeFail() {
    final e = failNextWrite;
    if (e == null) return;
    failNextWrite = null;
    throw e;
  }

  /// Every measurement as stored (tests check what a save sent).
  List<PatientMeasurement> get storedMeasurements => List.of(_measurements);

  /// Every field as stored.
  List<MeasurementField> get storedFields => List.of(_fields);

  @override
  Future<List<Patient>> fetchAll() async {
    await behaviour.gate();
    return List.of(_patients);
  }

  /// [fetchAll], filtered, summarised and paged as `list_patients` does.
  @override
  Future<ListPage<PatientListEntry>> fetchPage({
    String query = '',
    PatientGoal? goal,
    bool runningOnly = false,
    bool newestFirst = false,
    int page = 0,
    int pageSize = 50,
    DateTime? now,
  }) async {
    final patients = await fetchAll();
    final plans = _plansOf?.call() ?? _samplePlans;
    final entries = [
      for (final p in patients)
        if (Fold.matches(p.fullName, query) && (goal == null || p.goal == goal))
          _entryOf(p, plans),
    ].where((e) => !runningOnly || e.hasRunningPlan(now: now)).toList();
    int byName(PatientListEntry a, PatientListEntry b) {
      final n = Fold.of(
        a.record.fullName,
      ).compareTo(Fold.of(b.record.fullName));
      return n != 0 ? n : a.id.compareTo(b.id);
    }

    entries.sort((a, b) {
      if (newestFirst) {
        final da = a.lastPlanAt ?? a.record.createdAt;
        final db = b.lastPlanAt ?? b.record.createdAt;
        if (da != db) {
          if (da == null) return 1;
          if (db == null) return -1;
          return db.compareTo(da);
        }
      }
      return byName(a, b);
    });
    return fakePage(entries, page, pageSize);
  }

  static PatientListEntry _entryOf(Patient patient, List<Plan> plans) {
    final mine = [
      for (final p in plans)
        if (p.patientId == patient.id) p,
    ];
    DateTime? last;
    DateTime? until;
    for (final p in mine) {
      final made = p.createdAt?.toLocal();
      if (made == null) continue;
      if (last == null || made.isAfter(last)) last = made;
      final end = DateTime(
        made.year,
        made.month,
        made.day + max<int>(p.durationDays, 1) - 1,
      );
      if (until == null || end.isAfter(until)) until = end;
    }
    return PatientListEntry(
      record: patient,
      planCount: mine.length,
      totalDays: mine.fold(0, (a, p) => a + p.durationDays),
      lastPlanAt: last,
      runningUntil: until,
    );
  }

  @override
  Future<Patient> create(Patient patient) async {
    final created = Patient(
      id: 'pt-new-${_next++}',
      fullName: patient.fullName.trim(),
      sex: patient.sex,
      birthDate: patient.birthDate,
      heightCm: patient.heightCm,
      goal: patient.goal,
      phone: patient.phone,
      notes: patient.notes,
    );
    _patients.add(created);
    return created;
  }

  @override
  Future<Patient> update(Patient patient) async {
    final i = _patients.indexWhere((p) => p.id == patient.id);
    return _patients[i] = patient;
  }

  @override
  Future<void> delete(String id) async =>
      _patients.removeWhere((p) => p.id == id);

  @override
  Future<List<PatientMeasurement>> fetchMeasurements(String patientId) async {
    await behaviour.gate();
    // Any order, as the database may send rows of one day: the caller
    // sorts.
    return [
      for (final m in _measurements.reversed)
        if (m.patientId == patientId) m,
    ];
  }

  @override
  Future<PatientMeasurement> addMeasurement(PatientMeasurement m) async {
    _maybeFail();
    _checkCustom(m);
    final created = m.copyWith(
      id: 'm-new-${_next++}',
      createdAt: DateTime(2026, 11, 20).add(Duration(minutes: _next)),
    );
    _measurements.add(created);
    return created;
  }

  @override
  Future<PatientMeasurement> updateMeasurement(PatientMeasurement m) async {
    _maybeFail();
    final i = _measurements.indexWhere((x) => x.id == m.id);
    _checkCustom(m, old: _measurements[i]);
    return _measurements[i] = m;
  }

  @override
  Future<PatientMeasurement> restoreMeasurement(PatientMeasurement m) async {
    _maybeFail();
    _checkCustom(m, restore: true);
    _measurements.add(m);
    return m;
  }

  @override
  Future<void> deleteMeasurement(String id) async =>
      _measurements.removeWhere((m) => m.id == id);

  @override
  Future<List<MeasurementField>> fetchMeasurementFields() async {
    await behaviour.gate();
    return [..._fields]..sort(MeasurementField.compare);
  }

  @override
  Future<MeasurementField> addMeasurementField(MeasurementField f) async {
    _maybeFail();
    _checkLabel(f);
    _checkCap(f);
    final created = MeasurementField(
      id: '00000000-0000-4000-8000-${(_next++).toString().padLeft(12, '0')}',
      label: f.label.trim(),
      unit: f.unit.trim(),
      decimals: f.decimals,
      minValue: f.minValue,
      maxValue: f.maxValue,
      sortOrder: f.sortOrder,
      archived: f.archived,
    );
    _fields.add(created);
    return created;
  }

  @override
  Future<MeasurementField> updateMeasurementField(MeasurementField f) async {
    _maybeFail();
    _checkLabel(f);
    final i = _fields.indexWhere((x) => x.id == f.id);
    final was = _fields[i];
    _checkCap(f, was: was);
    if (was.archived != f.archived ||
        was.minValue != f.minValue ||
        was.maxValue != f.maxValue) {
      _rulesChangedAt[f.id] = DateTime.now();
    }
    return _fields[i] = f;
  }

  /// As the database's caps: 40 fields in use, 200 kept.
  void _checkCap(MeasurementField f, {MeasurementField? was}) {
    final others = [
      for (final x in _fields)
        if (x.id != f.id) x,
    ];
    final active = others.where((x) => !x.archived).length;
    if ((!f.archived && (was == null || was.archived) && active >= 40) ||
        (was == null && others.length >= 200)) {
      throw const MeasurementFailure(MeasurementFailureCode.fieldsFull);
    }
  }

  /// As the database's unique index: one live field per label.
  void _checkLabel(MeasurementField f) {
    if (f.archived) return;
    if (_fields.any(
      (x) => x.id != f.id && !x.archived && x.labelKey == f.labelKey,
    )) {
      throw const MeasurementFailure(MeasurementFailureCode.duplicateLabel);
    }
  }
}

/// The sample custom fields' ids (uuids, as the database's).
const sampleGripFieldId = '6f0c1d2e-0000-4000-8000-000000000001';
const sampleWristFieldId = '6f0c1d2e-0000-4000-8000-000000000002';

/// Three copies of a page-shaped image from test/fixtures.
class FakeRasterizer implements PdfPageRasterizer {
  const FakeRasterizer();

  @override
  Future<List<Uint8List>> pages(Uint8List pdf) async {
    final page = File('test/fixtures/pdf_page.png').readAsBytesSync();
    return [page, page, page];
  }
}

/// Provider overrides that point every service at its fake.
List<Override> fakeOverrides([
  FakeBehaviour behaviour = const FakeBehaviour(),
  AuthService? auth,
  AdminService? admin,
]) {
  final plans = FakePlanRepository(behaviour);
  return _fakeOverrides(behaviour, auth, admin, plans);
}

List<Override> _fakeOverrides(
  FakeBehaviour behaviour,
  AuthService? auth,
  AdminService? admin,
  FakePlanRepository plans,
) => [
  // Signed in as a dietitian unless a test passes another.
  authServiceProvider.overrideWithValue(auth ?? FakeAuthService()),
  adminServiceProvider.overrideWithValue(admin ?? FakeAdminService()),
  planRepositoryProvider.overrideWithValue(plans),
  // The patients' plan summaries count the plans stored above.
  patientRepositoryProvider.overrideWithValue(
    FakePatientRepository(behaviour, plans: () => plans.plans),
  ),
  recipeRepositoryProvider.overrideWithValue(FakeRecipeRepository(behaviour)),
  tipsRepositoryProvider.overrideWithValue(FakeTipsRepository(behaviour)),
  helperDrinkRepositoryProvider.overrideWithValue(
    FakeDrinkRepository(behaviour),
  ),
  supplementRepositoryProvider.overrideWithValue(
    FakeSupplementRepository(behaviour),
  ),
  exchangeFoodRepositoryProvider.overrideWithValue(
    FakeExchangeFoodRepository(behaviour),
  ),
  foodListRepositoryProvider.overrideWithValue(
    FakeFoodListRepository(behaviour),
  ),
  dietitianProfileRepositoryProvider.overrideWithValue(
    FakeProfileRepository(behaviour),
  ),
  pdfExportServiceProvider.overrideWithValue(FakePdfExportService(behaviour)),
  pdfRasterizerProvider.overrideWithValue(const FakeRasterizer()),
];
