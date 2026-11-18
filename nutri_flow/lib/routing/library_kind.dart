import 'package:flutter/widgets.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/theme/ink_icons.dart';

/// The libraries a plan draws on, as the app names and opens them.
///
/// Display text comes from [label], [itemNoun] and [description], in the
/// app's language.
enum LibraryKind {
  recipes(InkIcons.recipes),
  drinks(InkIcons.drink),
  supplements(InkIcons.pill),
  tips(InkIcons.tip),
  messages(InkIcons.quote),
  foodLists(InkIcons.listChecks);

  const LibraryKind(this.icon);
  final InkIcons icon;

  /// The library's name, e.g. "Recipes".
  String label(AppLocalizations l10n) => switch (this) {
    recipes => l10n.routingLibraryRecipes,
    drinks => l10n.routingLibraryDrinks,
    supplements => l10n.routingLibrarySupplements,
    tips => l10n.routingLibraryTips,
    messages => l10n.routingLibraryMessages,
    foodLists => l10n.routingLibraryFoodLists,
  };

  /// One item of the library, lower case, e.g. "recipe".
  String itemNoun(AppLocalizations l10n) => switch (this) {
    recipes => l10n.routingLibraryRecipe,
    drinks => l10n.routingLibraryDrink,
    supplements => l10n.routingLibrarySupplement,
    tips => l10n.routingLibraryTip,
    messages => l10n.routingLibraryMessage,
    foodLists => l10n.routingLibraryFoodListItem,
  };

  /// What the library is for, in one line.
  String description(AppLocalizations l10n) => switch (this) {
    recipes => l10n.routingLibraryRecipesLine,
    drinks => l10n.routingLibraryDrinksLine,
    supplements => l10n.routingLibrarySupplementsLine,
    tips => l10n.routingLibraryTipsLine,
    messages => l10n.routingLibraryMessagesLine,
    foodLists => l10n.routingLibraryFoodListsLine,
  };

  // Transitional: the Arabic text the fields used to hold, for callers not
  // yet moved to the methods above. Remove once nothing uses them.
  static final AppLocalizations _arabic = lookupAppLocalizations(
    const Locale('ar'),
  );

  @Deprecated('Use label(l10n): this is Arabic in every language.')
  String get title => label(_arabic);

  @Deprecated('Use itemNoun(l10n): this is Arabic in every language.')
  String get noun => itemNoun(_arabic);

  @Deprecated('Use description(l10n): this is Arabic in every language.')
  String get line => description(_arabic);
}
