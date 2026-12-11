import '../../data/models/recipe.dart';

/// Suche und Ordner-Hilfen für Rezeptlisten.
abstract final class RecipeSearch {
  /// Rezepte, deren Titel oder Zutaten [query] enthalten.
  static List<Recipe> filter(List<Recipe> recipes, String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return recipes;
    return recipes.where((recipe) {
      if (recipe.title.toLowerCase().contains(needle)) return true;
      return recipe.ingredientLines.any(
        (line) => line.toLowerCase().contains(needle),
      );
    }).toList();
  }

  /// Ordnername mit übergeordneten Ordnern, z. B. „Backen › Kuchen“.
  static String folderPath(RecipeFolder folder, List<RecipeFolder> all) {
    final byId = {for (final item in all) item.id: item};
    final names = <String>[folder.name];
    final visited = <String>{folder.id};
    var parent = folder.parentId;
    while (parent != null && visited.add(parent)) {
      final next = byId[parent];
      if (next == null) break;
      names.insert(0, next.name);
      parent = next.parentId;
    }
    return names.join(' › ');
  }

  /// Ordner in Baumreihenfolge mit Tiefe (für Auswahl und Verwaltung).
  static List<(RecipeFolder, int)> tree(List<RecipeFolder> folders) {
    final children = <String?, List<RecipeFolder>>{};
    final ids = {for (final folder in folders) folder.id};
    for (final folder in folders) {
      // Ordner mit fehlendem Elternordner erscheinen auf der obersten Ebene.
      final parent = ids.contains(folder.parentId) ? folder.parentId : null;
      (children[parent] ??= []).add(folder);
    }
    for (final list in children.values) {
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
    final result = <(RecipeFolder, int)>[];
    final visited = <String>{};
    void visit(String? parent, int depth) {
      for (final folder in children[parent] ?? const <RecipeFolder>[]) {
        if (!visited.add(folder.id)) continue;
        result.add((folder, depth));
        visit(folder.id, depth + 1);
      }
    }

    visit(null, 0);
    return result;
  }

  /// Name des ersten Ordners eines Rezepts oder `null`.
  /// Namen aller Ordner des Rezepts („Kuchen, Schnell“) oder `null`.
  static String? folderNames(Recipe recipe, List<RecipeFolder> folders) {
    final names = [
      for (final id in recipe.folderIds)
        ?folders.where((item) => item.id == id).firstOrNull?.name,
    ];
    return names.isEmpty ? null : names.join(', ');
  }
}
