import 'dart:ui' show Color;

import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/theme/ink_icons.dart';
import 'package:nutri_flow/theme/ink_tokens.dart';

/// How each exchange group is drawn. A group takes the colour of the macro
/// it mostly supplies, so the food bank and the charts agree: starch and
/// fruit are carbohydrate, meat is protein, fat is fat, vegetables are the
/// fibre group. Milk is a near-even mix, so it stays neutral rather than
/// claim one macro's colour.
InkIcons groupIcon(ExchangeGroup g) => switch (g) {
  ExchangeGroup.milk => InkIcons.milk,
  ExchangeGroup.vegetable => InkIcons.carrot,
  ExchangeGroup.fruit => InkIcons.apple,
  ExchangeGroup.starch => InkIcons.wheat,
  ExchangeGroup.meat => InkIcons.beef,
  ExchangeGroup.fat => InkIcons.droplet,
};

Color groupColor(ExchangeGroup g, InkColors c) => switch (g) {
  ExchangeGroup.starch || ExchangeGroup.fruit => c.carbs,
  ExchangeGroup.meat => c.protein,
  ExchangeGroup.fat => c.fat,
  ExchangeGroup.vegetable => c.fiber,
  ExchangeGroup.milk => c.inkMuted,
};
