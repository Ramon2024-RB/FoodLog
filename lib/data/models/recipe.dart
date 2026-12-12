/// Einheit für „Ergibt“ eines Rezepts.
///
/// Gespeichert wird [name] als Text (`recipes.yield_unit`); neue Einheiten
/// brauchen daher keine Schema-Änderung. Die Reihenfolge ist die Reihenfolge
/// der Auswahl im Rezept-Editor.
enum YieldUnit {
  portions('Portion', 'Portionen'),
  pieces('Stück', 'Stück'),
  cakes('Kuchen', 'Kuchen'),
  bread('Brot', 'Brote'),
  tray('Blech', 'Bleche');

  const YieldUnit(this.singular, this.plural);

  final String singular;
  final String plural;

  /// Einheit zum gespeicherten Schlüssel; Unbekanntes wird zu Portionen.
  static YieldUnit fromKey(String? key) => YieldUnit.values.firstWhere(
    (unit) => unit.name == key,
    orElse: () => YieldUnit.portions,
  );

  /// Text wie „4 Portionen“, „1 Portion“, „12 Stück“ oder „2 Bleche“.
  String format(int count) => '$count ${count == 1 ? singular : plural}';

  /// Kurzform für enge Zeilen: „4 Port.“, sonst wie [format] („2 Bleche“).
  String formatShort(int count) =>
      this == YieldUnit.portions ? '$count Port.' : format(count);
}

/// Eine Zeile der Zutatenliste: entweder eine Zutat (z. B. „250 g Mehl“)
/// oder eine Zwischenüberschrift (z. B. „Für den Teig“).
///
/// Zwischenüberschriften gliedern nur die Anzeige. Skalierung, Vorrats-
/// abgleich und Einkauf berücksichtigen ausschließlich Zutaten.
class IngredientEntry {
  const IngredientEntry.item(this.text) : isHeading = false;
  const IngredientEntry.heading(this.text) : isHeading = true;

  final String text;
  final bool isHeading;

  @override
  bool operator ==(Object other) =>
      other is IngredientEntry &&
      other.text == text &&
      other.isHeading == isHeading;

  @override
  int get hashCode => Object.hash(text, isHeading);

  @override
  String toString() => isHeading ? '## $text' : text;
}

/// Zutaten einer Gruppe; [title] ist `null` für Zutaten vor der ersten
/// Zwischenüberschrift.
class IngredientGroup {
  const IngredientGroup(this.title, this.lines);

  final String? title;
  final List<String> lines;
}

/// Ein Rezept mit Zutaten als Textzeilen (z. B. „250 g Mehl").
class Recipe {
  const Recipe({
    required this.id,
    required this.title,
    required this.description,
    required this.ingredients,
    required this.steps,
    required this.minutes,
    required this.yieldCount,
    required this.yieldUnit,
    required this.folderIds,
    required this.favorite,
  });

  final String id;
  final String title;
  final String description;
  final List<IngredientEntry> ingredients;
  final List<String> steps;
  final int minutes;

  /// Menge, die das Rezept ergibt – Grundlage der Skalierung.
  final int yieldCount;
  final YieldUnit yieldUnit;
  final List<String> folderIds;
  final bool favorite;

  /// Nur die Zutatenzeilen, ohne Zwischenüberschriften.
  List<String> get ingredientLines => [
    for (final entry in ingredients)
      if (!entry.isHeading) entry.text,
  ];

  /// Zutaten nach Zwischenüberschriften gruppiert; leere Gruppen entfallen.
  List<IngredientGroup> get ingredientGroups {
    final groups = <IngredientGroup>[];
    String? title;
    var lines = <String>[];
    void close() {
      if (lines.isNotEmpty) groups.add(IngredientGroup(title, lines));
    }

    for (final entry in ingredients) {
      if (entry.isHeading) {
        close();
        title = entry.text;
        lines = [];
      } else {
        lines.add(entry.text);
      }
    }
    close();
    return groups;
  }

  /// „Ergibt“ als Text, z. B. „4 Portionen“.
  String get yieldText => yieldUnit.format(yieldCount);

  Recipe copyWith({List<String>? folderIds, bool? favorite}) => Recipe(
    id: id,
    title: title,
    description: description,
    ingredients: ingredients,
    steps: steps,
    minutes: minutes,
    yieldCount: yieldCount,
    yieldUnit: yieldUnit,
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
