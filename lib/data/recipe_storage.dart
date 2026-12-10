import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart' as sqlite;

import 'app_database.dart';
import 'models/recipe.dart';

/// Rezepte, Rezeptordner und Rezeptfotos.
class RecipeStorage {
  RecipeStorage({DatabaseOpener? opener})
    : _opener = opener ?? AppDatabase.shared;

  final DatabaseOpener _opener;
  AppDatabase? _database;

  /// Öffnet die Datenbank. Mehrfache Aufrufe sind unschädlich; Fehler
  /// werden an den Aufrufer weitergegeben, ein erneuter Versuch ist möglich.
  Future<void> initialize() async {
    if (_database != null) return;
    _database = await _opener();
  }

  AppDatabase get _app {
    final database = _database;
    if (database == null) {
      throw StateError('Die Rezeptdatenbank ist nicht geöffnet.');
    }
    return database;
  }

  /// Absoluter Pfad eines gespeicherten Fotos für die Anzeige.
  File photoFile(RecipePhoto photo) => _app.photos.resolve(photo.path);

  /// Kopiert ein ausgewähltes Foto in den App-Ordner und liefert den
  /// relativen Pfad.
  Future<String> importPhoto(String sourcePath, String photoId) =>
      _app.photos.importPhoto(sourcePath, photoId);

  /// Löscht Fotodateien, die nicht (mehr) in der Datenbank stehen.
  Future<void> deletePhotoFiles(Iterable<String> relativePaths) =>
      _app.photos.delete(relativePaths);

  List<RecipeFolder> getFolders() {
    return _app.db
        .select('SELECT * FROM recipe_folders ORDER BY name COLLATE NOCASE')
        .map(
          (row) => RecipeFolder(
            id: row['id'] as String,
            name: row['name'] as String,
            parentId: row['parent_id'] as String?,
          ),
        )
        .toList();
  }

  List<Recipe> getRecipes() {
    return _app.db
        .select('SELECT * FROM recipes ORDER BY title COLLATE NOCASE')
        .map(_recipeFromRow)
        .toList();
  }

  /// Rezept mit [id] oder `null`, wenn es nicht (mehr) existiert.
  Recipe? getRecipe(String id) {
    final rows = _app.db.select('SELECT * FROM recipes WHERE id = ?', [id]);
    return rows.isEmpty ? null : _recipeFromRow(rows.first);
  }

  static Recipe _recipeFromRow(sqlite.Row row) => Recipe(
    id: row['id'] as String,
    title: row['title'] as String,
    description: row['description'] as String,
    ingredients: decodeIngredients(row['ingredients'] as String),
    steps: List<String>.from(jsonDecode(row['steps'] as String) as List),
    minutes: row['minutes'] as int,
    yieldCount: row['yield_count'] as int,
    yieldUnit: YieldUnit.fromKey(row['yield_unit'] as String?),
    folderIds: List<String>.from(
      jsonDecode(row['folder_ids'] as String) as List,
    ),
    favorite: (row['favorite'] as int) == 1,
  );

  /// Zutatenliste aus JSON: Text = Zutat, `{"heading": …}` = Zwischen-
  /// überschrift.
  static List<IngredientEntry> decodeIngredients(String json) => [
    for (final value in jsonDecode(json) as List)
      if (value is Map)
        IngredientEntry.heading(value['heading'] as String)
      else
        IngredientEntry.item(value as String),
  ];

  static String encodeIngredients(List<IngredientEntry> entries) => jsonEncode([
    for (final entry in entries)
      if (entry.isHeading) {'heading': entry.text} else entry.text,
  ]);

  void saveFolder(RecipeFolder folder) {
    _app.db.execute(
      'INSERT OR REPLACE INTO recipe_folders (id, name, parent_id) '
      'VALUES (?, ?, ?)',
      [folder.id, folder.name, folder.parentId],
    );
  }

  /// Verschiebt einen Ordner, ohne Zyklen im Ordnerbaum zuzulassen.
  void moveFolder(RecipeFolder folder, String? newParentId) {
    if (newParentId == folder.id) {
      throw StateError('Ein Ordner kann nicht in sich selbst liegen.');
    }
    final all = getFolders();
    var current = newParentId;
    final visited = <String>{};
    while (current != null) {
      if (current == folder.id || !visited.add(current)) {
        throw StateError(
          'Ein Ordner kann nicht in einen Unterordner verschoben werden.',
        );
      }
      final match = all.where((f) => f.id == current).firstOrNull;
      if (match == null) throw StateError('Zielordner nicht gefunden.');
      current = match.parentId;
    }
    saveFolder(
      RecipeFolder(id: folder.id, name: folder.name, parentId: newParentId),
    );
  }

  /// Entfernt nur den Ordner. Direkte Unterordner rücken eine Ebene nach
  /// oben; Rezepte, Fotos und andere Ordnerzuordnungen bleiben erhalten.
  void deleteFolder(RecipeFolder folder) {
    _app.transaction(() {
      _app.db.execute(
        'UPDATE recipe_folders SET parent_id = ? WHERE parent_id = ?',
        [folder.parentId, folder.id],
      );
      for (final recipe in getRecipes()) {
        if (!recipe.folderIds.contains(folder.id)) continue;
        saveRecipe(
          recipe.copyWith(
            folderIds: recipe.folderIds.where((id) => id != folder.id).toList(),
          ),
        );
      }
      _app.db.execute('DELETE FROM recipe_folders WHERE id = ?', [folder.id]);
    });
  }

  void saveRecipe(Recipe recipe) {
    _app.db.execute(
      '''
      INSERT OR REPLACE INTO recipes
      (id, title, description, ingredients, steps,
       minutes, yield_count, yield_unit, folder_ids, favorite)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        recipe.id,
        recipe.title,
        recipe.description,
        encodeIngredients(recipe.ingredients),
        jsonEncode(recipe.steps),
        recipe.minutes,
        recipe.yieldCount,
        recipe.yieldUnit.name,
        jsonEncode(recipe.folderIds),
        recipe.favorite ? 1 : 0,
      ],
    );
  }

  List<RecipePhoto> getPhotos(String recipeId) {
    return _app.db
        .select(
          'SELECT * FROM recipe_photos WHERE recipe_id = ? ORDER BY position',
          [recipeId],
        )
        .map(
          (row) => RecipePhoto(
            id: row['id'] as String,
            recipeId: row['recipe_id'] as String,
            path: row['file_path'] as String,
            stepIndex: row['step_index'] as int?,
            position: row['position'] as int,
          ),
        )
        .toList();
  }

  /// Speichert Rezept und Fotos gemeinsam. Dateien von Fotos, die dabei
  /// wegfallen, werden nach erfolgreichem Speichern gelöscht.
  Future<void> saveRecipeWithPhotos(
    Recipe recipe,
    List<RecipePhoto> photos,
  ) async {
    final removed = _app.transaction(() {
      final previous = getPhotos(recipe.id).map((photo) => photo.path).toSet();
      saveRecipe(recipe);
      _replacePhotos(recipe.id, photos);
      return previous.difference(photos.map((photo) => photo.path).toSet());
    });
    await deletePhotoFiles(removed);
  }

  void _replacePhotos(String recipeId, List<RecipePhoto> photos) {
    _app.db.execute('DELETE FROM recipe_photos WHERE recipe_id = ?', [
      recipeId,
    ]);
    for (var i = 0; i < photos.length; i++) {
      final photo = photos[i];
      _app.db.execute(
        'INSERT INTO recipe_photos '
        '(id, recipe_id, file_path, step_index, position) '
        'VALUES (?, ?, ?, ?, ?)',
        [photo.id, recipeId, photo.path, photo.stepIndex, i],
      );
    }
  }

  /// Löscht ein Rezept samt Fotos in einer Transaktion; die Fotodateien
  /// werden danach entfernt. Einträge im Essensplan bleiben mit ihrem
  /// gespeicherten Titel lesbar.
  Future<void> deleteRecipe(String id) async {
    final paths = _app.transaction(() {
      final photoPaths = getPhotos(id).map((photo) => photo.path).toList();
      _app.db.execute('DELETE FROM recipe_photos WHERE recipe_id = ?', [id]);
      _app.db.execute('DELETE FROM recipes WHERE id = ?', [id]);
      _app.db.execute(
        'UPDATE meal_plan SET recipe_id = NULL WHERE recipe_id = ?',
        [id],
      );
      return photoPaths;
    });
    await deletePhotoFiles(paths);
  }
}
