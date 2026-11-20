import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/plan_meal.dart';

/// One item of a meal block: a dish or a portion. Both kinds share one
/// `sort_order` sequence inside a block.
sealed class BlockItem {
  const BlockItem();

  int get sortOrder;
}

final class DishItem extends BlockItem {
  const DishItem(this.meal);
  final PlanMeal meal;

  @override
  int get sortOrder => meal.sortOrder;
}

final class PortionItem extends BlockItem {
  const PortionItem(this.food);
  final MealFoodItem food;

  @override
  int get sortOrder => food.sortOrder;
}

/// A block's dishes and portions in one list, by `sort_order`, a dish
/// before a portion at the same place. Each list keeps its own order for
/// equal places (by id, as loaded), as the PDF orders them. Blocks saved
/// before the shared order (each kind numbered from 0) had their portions
/// moved after their dishes by migration 20261120110000_plan_style, so
/// they read as they always did.
///
/// [dishes] and [portions] each come in their own order (by `sort_order`).
List<BlockItem> mergeBlockItems(
  List<PlanMeal> dishes,
  List<MealFoodItem> portions,
) {
  final out = <BlockItem>[];
  var d = 0;
  var p = 0;
  while (d < dishes.length || p < portions.length) {
    if (p >= portions.length ||
        (d < dishes.length && dishes[d].sortOrder <= portions[p].sortOrder)) {
      out.add(DishItem(dishes[d++]));
    } else {
      out.add(PortionItem(portions[p++]));
    }
  }
  return out;
}

/// The place for a new item at the end of a block: one past the last
/// place either kind holds (0 in an empty block).
int nextSortOrder(Iterable<PlanMeal> dishes, Iterable<MealFoodItem> portions) {
  var last = -1;
  for (final m in dishes) {
    if (m.sortOrder > last) last = m.sortOrder;
  }
  for (final f in portions) {
    if (f.sortOrder > last) last = f.sortOrder;
  }
  return last + 1;
}
