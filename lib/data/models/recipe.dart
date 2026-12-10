/// Ein Rezept mit Zutaten als Textzeilen (z. B. „250 g Mehl").
class Recipe {
  const Recipe({
    required this.id,
    required this.title,
    required this.description,
    required this.ingredients,
    required this.steps,
    required this.minutes,
    required this.servings,
    required this.folderIds,
    required this.favorite,
  });

  final String id;
  final String title;
  final String description;
  final List<String> ingredients;
  final List<String> steps;
  final int minutes;
  final int servings;
  final List<String> folderIds;
  final bool favorite;

  Recipe copyWith({List<String>? folderIds, bool? favorite}) => Recipe(
    id: id,
    title: title,
    description: description,
    ingredients: ingredients,
    steps: steps,
    minutes: minutes,
    servings: servings,
    folderIds: folderIds ?? this.folderIds,
    favorite: favorite ?? this.favorite,
  );
}

/// Ordner für Rezepte; Ordner können verschachtelt sein.
class RecipeFolder {
  const RecipeFolder({
    required this.id,
    required this.name,
    required this.parentId,
  });

  final String id;
  final String name;
  final String? parentId;
}

/// Foto zu einem Rezept.
///
/// [path] ist relativ zum Dokumente-Verzeichnis der App
/// (z. B. `recipe_photos/<id>.jpg`), weil sich der absolute Pfad des
/// App-Containers unter iOS bei Updates ändern kann.
class RecipePhoto {
  const RecipePhoto({
    required this.id,
    required this.recipeId,
    required this.path,
    required this.stepIndex,
    required this.position,
  });

  /// Kennzeichnet das Titelbild in [stepIndex].
  static const int coverStepIndex = -1;

  final String id;
  final String recipeId;
  final String path;

  /// `null` = weiteres Bild, [coverStepIndex] = Titelbild,
  /// sonst Index des Zubereitungsschritts.
  final int? stepIndex;
  final int position;

  bool get isCover => stepIndex == coverStepIndex;

  RecipePhoto withStepIndex(int? newStepIndex) => RecipePhoto(
    id: id,
    recipeId: recipeId,
    path: path,
    stepIndex: newStepIndex,
    position: position,
  );
}
