import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/app_database.dart';
import 'package:foodlog/data/recipe_storage.dart';
import 'package:foodlog/data/schema.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

/// Legt Datenbanken im Format der Versionen bis 0.9 an.
void _createLegacyFiles(String directory, {required String photoPath}) {
  final recipes = sqlite3.open(p.join(directory, 'foodlog_recipes.db'));
  recipes.execute(
    'CREATE TABLE recipe_folders (id TEXT PRIMARY KEY, name TEXT NOT NULL, '
    'parent_id TEXT)',
  );
  recipes.execute(
    'CREATE TABLE recipes (id TEXT PRIMARY KEY, title TEXT NOT NULL, '
    'description TEXT NOT NULL, ingredients TEXT NOT NULL, '
    'steps TEXT NOT NULL, minutes INTEGER NOT NULL, '
    'servings INTEGER NOT NULL, folder_ids TEXT NOT NULL, '
    'favorite INTEGER NOT NULL DEFAULT 0)',
  );
  recipes.execute(
    'CREATE TABLE recipe_photos (id TEXT PRIMARY KEY, recipe_id TEXT NOT NULL, '
    'file_path TEXT NOT NULL, step_index INTEGER, '
    'position INTEGER NOT NULL DEFAULT 0)',
  );
  recipes.execute("INSERT INTO recipe_folders VALUES ('f1', 'Kuchen', NULL)");
  recipes.execute(
    "INSERT INTO recipes VALUES ('r1', 'Pfannkuchen', 'Schnell', "
    '\'["250 g Mehl","1/2 TL Salz"]\', \'["Verrühren"]\', 20, 2, '
    '\'["f1"]\', 1)',
  );
  recipes.execute("INSERT INTO recipe_photos VALUES ('p1', 'r1', ?, -1, 0)", [
    photoPath,
  ]);
  recipes.close();

  final pantry = sqlite3.open(p.join(directory, 'foodlog_pantry.db'));
  pantry.execute(
    'CREATE TABLE pantry_items (id TEXT PRIMARY KEY, name TEXT NOT NULL, '
    'quantity REAL NOT NULL, unit TEXT NOT NULL, category TEXT NOT NULL, '
    "location TEXT NOT NULL, note TEXT NOT NULL DEFAULT '', "
    'best_before TEXT, created_at TEXT NOT NULL, updated_at TEXT NOT NULL)',
  );
  pantry.execute(
    'CREATE TABLE shopping_items (id TEXT PRIMARY KEY, name TEXT NOT NULL, '
    'quantity REAL NOT NULL, unit TEXT NOT NULL, '
    'completed INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL, '
    'updated_at TEXT NOT NULL)',
  );
  pantry.execute(
    "INSERT INTO pantry_items VALUES ('i1', 'Milch', 1.5, 'l', "
    "'Milchprodukte & Eier', 'Kühlschrank', '', '2026-12-24', "
    "'2026-11-01T10:00:00.000', '2026-11-02T10:00:00.000')",
  );
  pantry.execute(
    "INSERT INTO shopping_items VALUES ('s1', 'Butter', 1, 'Packung', 0, "
    "'2026-11-01T10:00:00.000', '2026-11-01T10:00:00.000')",
  );
  pantry.close();
}

void main() {
  late Directory directory;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('foodlog_migration_');
  });

  tearDown(() => directory.deleteSync(recursive: true));

  test('neue Datenbank erhält die aktuelle Schemaversion', () {
    final database = AppDatabase.openInDirectory(directory.path);
    addTearDown(database.close);
    expect(
      DatabaseSchema.versionOf(database.db),
      DatabaseSchema.currentVersion,
    );
    expect(DatabaseSchema.currentVersion, 2);
  });

  test('Altdaten aus beiden Dateien werden vollständig übernommen', () async {
    const oldPath =
        '/var/mobile/Containers/Data/Application/'
        '0A1B2C3D-0000-1111-2222-333344445555/Documents/recipe_photos/123.jpg';
    _createLegacyFiles(directory.path, photoPath: oldPath);

    final database = AppDatabase.openInDirectory(directory.path);
    addTearDown(database.close);
    final db = database.db;

    expect(db.select('SELECT * FROM recipe_folders'), hasLength(1));
    final recipe = db.select('SELECT * FROM recipes').single;
    expect(recipe['title'], 'Pfannkuchen');
    expect(recipe['favorite'], 1);
    final item = db.select('SELECT * FROM pantry_items').single;
    expect(item['quantity'], 1.5);
    expect(item['best_before'], '2026-12-24');
    expect(db.select('SELECT * FROM shopping_items').single['name'], 'Butter');

    // Absolute Fotopfade aus 0.x werden auf den relativen Teil gekürzt.
    final photo = db.select('SELECT file_path FROM recipe_photos').single;
    expect(photo['file_path'], 'recipe_photos/123.jpg');

    final storage = RecipeStorage(opener: () async => database);
    await storage.initialize();
    final cover = storage.getPhotos('r1').single;
    expect(
      storage.photoFile(cover).path,
      p.join(directory.path, 'recipe_photos', '123.jpg'),
    );
    expect(storage.getRecipes().single.ingredients, [
      '250 g Mehl',
      '1/2 TL Salz',
    ]);

    // Altdateien werden umbenannt und nicht erneut eingelesen.
    for (final name in AppDatabase.legacyFileNames) {
      expect(File(p.join(directory.path, name)).existsSync(), isFalse);
      expect(
        File(p.join(directory.path, '$name${AppDatabase.legacyBackupSuffix}'))
            .existsSync(),
        isTrue,
      );
    }
  });

  test('erneutes Öffnen ändert nichts und verdoppelt keine Daten', () {
    _createLegacyFiles(
      directory.path,
      photoPath: '/old/Documents/recipe_photos/1.png',
    );
    AppDatabase.openInDirectory(directory.path).close();
    final database = AppDatabase.openInDirectory(directory.path);
    addTearDown(database.close);
    expect(database.db.select('SELECT * FROM recipes'), hasLength(1));
    expect(database.db.select('SELECT * FROM pantry_items'), hasLength(1));
  });

  test('Migration von Version 1 kürzt nur absolute Fotopfade', () {
    final db = sqlite3.openInMemory();
    addTearDown(db.close);
    db.execute('PRAGMA user_version = 0');
    // Version 1 herstellen, ohne die Fotopfad-Migration auszuführen.
    DatabaseSchema.migrate(db);
    db.execute('PRAGMA user_version = 1');
    db.execute(
      "INSERT INTO recipe_photos VALUES "
      "('a', 'r', '/private/var/x/Documents/recipe_photos/a.jpg', NULL, 0), "
      "('b', 'r', 'recipe_photos/b.jpg', 0, 1), "
      r"('c', 'r', 'C:\Users\x\Documents\recipe_photos\c.heic', 1, 2)",
    );
    DatabaseSchema.migrate(db);
    final paths = db
        .select('SELECT file_path FROM recipe_photos ORDER BY id')
        .map((row) => row['file_path'])
        .toList();
    expect(paths, [
      'recipe_photos/a.jpg',
      'recipe_photos/b.jpg',
      'recipe_photos/c.heic',
    ]);
    expect(DatabaseSchema.versionOf(db), 2);
  });

  test('Datenbank aus neuerer App-Version wird nicht verändert', () {
    final db = sqlite3.openInMemory();
    addTearDown(db.close);
    db.execute('PRAGMA user_version = 99');
    expect(() => DatabaseSchema.migrate(db), throwsStateError);
    expect(DatabaseSchema.versionOf(db), 99);
  });

  test(
    'fehlgeschlagene Übernahme rollt zurück und lässt Altdateien liegen',
    () {
      // Eine beschädigte Altdatei: Tabelle mit fehlenden Pflichtspalten.
      final broken = sqlite3.open(p.join(directory.path, 'foodlog_pantry.db'));
      broken.execute('CREATE TABLE pantry_items (id TEXT PRIMARY KEY)');
      broken.execute("INSERT INTO pantry_items VALUES ('x')");
      broken.close();

      expect(
        () => AppDatabase.openInDirectory(directory.path),
        throwsA(isA<SqliteException>()),
      );
      expect(
        File(p.join(directory.path, 'foodlog_pantry.db')).existsSync(),
        isTrue,
      );
      final check = sqlite3.open(p.join(directory.path, AppDatabase.fileName));
      addTearDown(check.close);
      expect(DatabaseSchema.versionOf(check), 0);
    },
  );
}
