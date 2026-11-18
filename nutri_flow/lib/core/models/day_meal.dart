import 'package:nutri_flow/core/models/meal_type.dart';

/// One meal of a day, in the day's order: a type, an optional name
/// (snacks can be renamed) and a position. A day may hold any number of
/// snacks, anywhere.
class DayMeal {
  const DayMeal({
    required this.id,
    required this.planDayId,
    required this.mealType,
    this.title,
    this.position = 0,
  });

  factory DayMeal.fromMap(Map<String, dynamic> m) => DayMeal(
    id: m['id'] as String,
    planDayId: m['plan_day_id'] as String,
    mealType: MealType.fromValue(m['meal_type'] as String? ?? 'snack'),
    title: switch ((m['title'] as String?)?.trim()) {
      final String t when t.isNotEmpty => t,
      _ => null,
    },
    position: (m['position'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String planDayId;
  final MealType mealType;
  final String? title;
  final int position;

  bool get isSnack => mealType == MealType.snack;

  Map<String, dynamic> toInsertMap() => {
    'plan_day_id': planDayId,
    'meal_type': mealType.value,
    'title': title,
    'position': position,
  };

  DayMeal copyWith({int? position, String? Function()? title}) => DayMeal(
    id: id,
    planDayId: planDayId,
    mealType: mealType,
    title: title == null ? this.title : title(),
    position: position ?? this.position,
  );
}

/// How a block is named on screen and in the PDF, as data: its own
/// `title`, or its type with an `ordinal` when the day holds several
/// blocks of that type ("Snack 2"). The l10n layer turns it into text
/// (`dayMealLabels` in `lib/l10n/app_labels.dart`).
typedef DayMealName = ({MealType type, String? title, int? ordinal});

/// The [DayMealName] of each block, by block id.
Map<String, DayMealName> dayMealNames(List<DayMeal> blocks) {
  final totals = <MealType, int>{};
  for (final b in blocks) {
    totals[b.mealType] = (totals[b.mealType] ?? 0) + 1;
  }
  final seen = <MealType, int>{};
  return {
    for (final b in blocks)
      b.id: () {
        final n = seen[b.mealType] = (seen[b.mealType] ?? 0) + 1;
        return (
          type: b.mealType,
          title: b.title,
          ordinal: (totals[b.mealType] ?? 0) > 1 ? n : null,
        );
      }(),
  };
}

/// The five blocks every new day starts with (mirrors seed_day_meals()).
const List<MealType> defaultDayMealTypes = [
  MealType.breakfast,
  MealType.lunch,
  MealType.dinner,
  MealType.salad,
  MealType.snack,
];
