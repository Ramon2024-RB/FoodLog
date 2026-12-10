import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/data/photo_files.dart';
import 'package:foodlog/data/recipe_storage.dart';
import 'package:path/path.dart' as p;

import '../support/temp_database.dart';

const _recipe = Recipe(
  id: 'r1',
  title: 'Gemüsesuppe',
  description: '',
  ingredients: ['2 Karotten', '1 l Brühe'],
  steps: ['Schneiden', 'Kochen'],
  minutes: 30,
  servings: 2,
  folderIds: ['f1'],
  favorite: false,
);

RecipePhoto _photo(String id, String path, int? stepIndex) => RecipePhoto(
  id: id,
  recipeId: _recipe.id,
  path: path,
  stepIndex: stepIndex,
  position: 0,
);

void main() {
  late TempDatabase temp;
  late RecipeStorage storage;
  late File source;

  setUp(() async {
    temp = TempDatabase.create();
    storage = RecipeStorage(opener: temp.opener);
    await storage.initialize();
    source = File(p.join(temp.directory.path, 'picked.JPG'))
      ..writeAsBytesSync([1, 2, 3]);
  });

  tearDown(() => temp.dispose());

  test('doppelte Initialisierung ist unschädlich', () async {
    await storage.initialize();
    await storage.initialize();
    expect(storage.getRecipes(), isEmpty);
  });

  test(
    'Fehler beim Öffnen wird gemeldet, ein neuer Versuch ist möglich',
    () async {
      var attempts = 0;
      final flaky = RecipeStorage(
        opener: () async {
          attempts++;
          if (attempts == 1) throw const FileSystemException('nicht bereit');
          return temp.database;
        },
      );
      await expectLater(
        flaky.initialize(),
        throwsA(isA<FileSystemException>()),
      );
      await flaky.initialize();
      expect(flaky.getRecipes(), isEmpty);
    },
  );

  test('importierte Fotos werden relativ gespeichert', () async {
    final relative = await storage.importPhoto(source.path, 'p1');
    expect(relative, 'recipe_photos/p1.jpg');
    expect(storage.photoFile(_photo('p1', relative, -1)).existsSync(), isTrue);
  });

  test('entfernte Fotos werden beim Speichern gelöscht', () async {
    final cover = await storage.importPhoto(source.path, 'cover');
    final step = await storage.importPhoto(source.path, 'step');
    await storage.saveRecipeWithPhotos(_recipe, [
      _photo('cover', cover, RecipePhoto.coverStepIndex),
      _photo('step', step, 0),
    ]);

    await storage.saveRecipeWithPhotos(_recipe, [
      _photo('cover', cover, RecipePhoto.coverStepIndex),
    ]);

    expect(storage.getPhotos(_recipe.id).single.isCover, isTrue);
    expect(temp.database.photos.resolve(cover).existsSync(), isTrue);
    expect(temp.database.photos.resolve(step).existsSync(), isFalse);
  });

  test('Löschen eines Rezepts entfernt Datensätze und Fotodateien', () async {
    final cover = await storage.importPhoto(source.path, 'cover');
    await storage.saveRecipeWithPhotos(_recipe, [
      _photo('cover', cover, RecipePhoto.coverStepIndex),
    ]);

    await storage.deleteRecipe(_recipe.id);

    expect(storage.getRecipes(), isEmpty);
    expect(storage.getPhotos(_recipe.id), isEmpty);
    expect(temp.database.photos.resolve(cover).existsSync(), isFalse);
  });

  test('fehlende Fotodateien beim Löschen sind kein Fehler', () async {
    await storage.saveRecipeWithPhotos(_recipe, [
      _photo('weg', 'recipe_photos/weg.jpg', null),
    ]);
    await storage.deleteRecipe(_recipe.id);
    expect(storage.getRecipes(), isEmpty);
  });

  test('Ordner löschen entfernt nur die Zuordnung', () {
    storage.saveFolder(
      const RecipeFolder(id: 'f1', name: 'Suppen', parentId: null),
    );
    storage.saveFolder(
      const RecipeFolder(id: 'f2', name: 'Klar', parentId: 'f1'),
    );
    storage.saveRecipe(_recipe);

    storage.deleteFolder(
      const RecipeFolder(id: 'f1', name: 'Suppen', parentId: null),
    );

    expect(storage.getRecipes().single.folderIds, isEmpty);
    expect(storage.getFolders().single.parentId, isNull);
  });

  test('Ordner lassen sich nicht in eigene Unterordner verschieben', () {
    const parent = RecipeFolder(id: 'a', name: 'A', parentId: null);
    storage.saveFolder(parent);
    storage.saveFolder(const RecipeFolder(id: 'b', name: 'B', parentId: 'a'));
    expect(() => storage.moveFolder(parent, 'b'), throwsStateError);
    expect(() => storage.moveFolder(parent, 'a'), throwsStateError);
  });

  test('relativePathFor kürzt nur absolute Pfade', () {
    expect(
      PhotoFiles.relativePathFor('/var/mobile/x/Documents/recipe_photos/1.jpg'),
      'recipe_photos/1.jpg',
    );
    expect(
      PhotoFiles.relativePathFor('recipe_photos/2.png'),
      'recipe_photos/2.png',
    );
  });
}
