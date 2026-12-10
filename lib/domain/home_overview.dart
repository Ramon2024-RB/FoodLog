/// Datenquellen der Startseite: heute geplant, läuft bald ab, jetzt kochbar
/// und Einkaufsliste.
library;

import '../data/models/meal_plan_entry.dart';
import '../data/models/pantry_item.dart';
import '../data/models/recipe.dart';
import '../data/models/shopping_item.dart';
import 'ingredient_matcher.dart';
import 'shelf_life.dart';

class HomeOverview {
  const HomeOverview({
    required this.today,
    required this.expiring,
    required this.cookable,
    required this.openShoppingCount,
    required this.firstShoppingItems,
  });

  static const int expiringLimit = 5;
  static const int cookableLimit = 3;
  static const int shoppingPreview = 3;

  /// Heutige Einträge (Mittag vor Abend).
  final List<MealPlanEntry> today;

  /// Bis zu [expiringLimit] Artikel, Abgelaufenes zuerst.
  final List<PantryItem> expiring;

  /// Kochbare Rezepte: alles da oder höchstens eine fehlende Zutat;
  /// vollständig vorrätige zuerst. Die Startseite zeigt die ersten
  /// [cookableLimit].
  final List<RecipeMatch> cookable;
  final int openShoppingCount;
  final List<ShoppingItem> firstShoppingItems;

  static HomeOverview build({
    required DateTime now,
    required List<MealPlanEntry> plan,
    required List<Recipe> recipes,
    required List<PantryItem> pantry,
    required List<ShoppingItem> shopping,
  }) {
    final day = ShelfLife.dateOnly(now);
    final today =
        plan.where((entry) => ShelfLife.dateOnly(entry.date) == day).toList()
          ..sort((a, b) => a.slot.index.compareTo(b.slot.index));
    final open = shopping.where((item) => !item.completed).toList();
    return HomeOverview(
      today: today,
      expiring: ShelfLife.expiringSoon(pantry, day, limit: expiringLimit),
      cookable: cookableRecipes(recipes, pantry, day),
      openShoppingCount: open.length,
      firstShoppingItems: open.take(shoppingPreview).toList(),
    );
  }

  /// Rezepte, bei denen alles da ist oder genau eine Zutat fehlt (ohne
  /// unklare Zutaten). Sortiert: „Alles da“ zuerst, dann alphabetisch.
  static List<RecipeMatch> cookableRecipes(
    List<Recipe> recipes,
    List<PantryItem> pantry,
    DateTime today,
  ) {
    final matches = recipes
        .map(
          (recipe) => IngredientMatcher.match(
            recipe,
            pantry,
            recipe.yieldCount > 0 ? recipe.yieldCount : 1,
            today: today,
          ),
        )
        .where(
          (match) =>
              match.ingredients.isNotEmpty &&
              match.verify == 0 &&
              match.missing <= 1,
        )
        .toList();
    matches.sort((a, b) {
      final byMissing = a.missing.compareTo(b.missing);
      if (byMissing != 0) return byMissing;
      return a.recipe.title.toLowerCase().compareTo(
        b.recipe.title.toLowerCase(),
      );
    });
    return matches;
  }
}
