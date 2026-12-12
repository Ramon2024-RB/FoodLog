/// „Was kann ich kochen?“: teilt Rezepte nach fehlenden Zutaten in Gruppen.
library;

import '../data/models/pantry_item.dart';
import '../data/models/recipe.dart';
import 'ingredient_matcher.dart';

class CookSuggestions {
  const CookSuggestions({
    required this.ready,
    required this.almost,
    required this.more,
  });

  /// Höchstzahl fehlender Zutaten für „Fast alles da“.
  static const int almostLimit = 2;

  /// „Alles da“.
  final List<RecipeMatch> ready;

  /// „Fast alles da“: 1 bis [almostLimit] fehlende Zutaten.
  final List<RecipeMatch> almost;

  /// „Dafür fehlt mehr“: mehr als [almostLimit] fehlende Zutaten.
  final List<RecipeMatch> more;

  bool get isEmpty => ready.isEmpty && almost.isEmpty && more.isEmpty;

  /// Gleicht alle Rezepte mit dem Vorrat ab (für „Ergibt“). Rezepte ohne
  /// Zutaten oder mit unklaren Zutaten („bitte prüfen“) fehlen. Jede Gruppe
  /// ist nach Anzahl fehlender Zutaten, dann nach Titel sortiert.
  static CookSuggestions of(
    List<Recipe> recipes,
    List<PantryItem> pantry, {
    DateTime? today,
  }) {
    final matches = [
      for (final recipe in recipes)
        IngredientMatcher.match(
          recipe,
          pantry,
          recipe.yieldCount > 0 ? recipe.yieldCount : 1,
          today: today,
        ),
    ].where((match) => match.ingredients.isNotEmpty && match.verify == 0);
    final sorted = matches.toList()
      ..sort((a, b) {
        final byMissing = a.missing.compareTo(b.missing);
        if (byMissing != 0) return byMissing;
        return a.recipe.title.toLowerCase().compareTo(
          b.recipe.title.toLowerCase(),
        );
      });
    return CookSuggestions(
      ready: sorted.where((match) => match.missing == 0).toList(),
      almost: sorted
          .where((match) => match.missing > 0 && match.missing <= almostLimit)
          .toList(),
      more: sorted.where((match) => match.missing > almostLimit).toList(),
    );
  }
}
