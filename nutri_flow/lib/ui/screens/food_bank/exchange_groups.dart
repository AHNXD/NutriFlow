import 'dart:ui' show Color;

import '../../../models/exchange_math.dart';
import '../../charts/bars.dart';
import '../../icons/ink_icons.dart';
import '../../theme/ink_tokens.dart';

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

/// The group's macro, when it has a dominant one.
Macro? groupMacro(ExchangeGroup g) => switch (g) {
  ExchangeGroup.starch || ExchangeGroup.fruit => Macro.carbs,
  ExchangeGroup.meat => Macro.protein,
  ExchangeGroup.fat => Macro.fat,
  _ => null,
};
