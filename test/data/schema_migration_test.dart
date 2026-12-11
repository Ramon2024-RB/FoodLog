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

/// Schema der Version 1: die Tabellen aus 0.9 in einer Datei.
void _createVersion1(Database db) {
  for (final statement in _version1Tables) {
    db.execute(statement);
  }
  db.execute('PRAGMA user_version = 1');
}

const _version1Tables = [
  'CREATE TABLE recipe_folders (id TEXT PRIMARY KEY, name TEXT NOT NULL, '
      'parent_id TEXT)',
  'CREATE TABLE recipes (id TEXT PRIMARY KEY, title TEXT NOT NULL, '
      'description TEXT NOT NULL, ingredients TEXT NOT NULL, '
      'steps TEXT NOT NULL, minutes INTEGER NOT NULL, '
      'servings INTEGER NOT NULL, folder_ids TEXT NOT NULL, '
      'favorite INTEGER NOT NULL DEFAULT 0)',
  'CREATE TABLE recipe_photos (id TEXT PRIMARY KEY, recipe_id TEXT NOT NULL, '
      'file_path TEXT NOT NULL, step_index INTEGER, '
      'position INTEGER NOT NULL DEFAULT 0)',
  'CREATE TABLE pantry_items (id TEXT PRIMARY KEY, name TEXT NOT NULL, '
      'quantity REAL NOT NULL, unit TEXT NOT NULL, category TEXT NOT NULL, '
      "location TEXT NOT NULL, note TEXT NOT NULL DEFAULT '', "
      'best_before TEXT, created_at TEXT NOT NULL, updated_at TEXT NOT NULL)',
  'CREATE TABLE shopping_items (id TEXT PRIMARY KEY, name TEXT NOT NULL, '
      'quantity REAL NOT NULL, unit TEXT NOT NULL, '
      'completed INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL, '
      'updated_at TEXT NOT NULL)',
];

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
    expect(DatabaseSchema.currentVersion, 3);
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
    expect(item['expiry_date'], '2026-12-24');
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
    expect(storage.getRecipes().single.ingredientLines, [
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
    _createVersion1(db);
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
    expect(DatabaseSchema.versionOf(db), 3);
  });

  test('Migration auf Version 3 übernimmt Vorrat, Einkauf und Rezepte', () {
    final db = sqlite3.openInMemory();
    addTearDown(db.close);
    _createVersion1(db);
    db.execute('PRAGMA user_version = 2');
    db.execute(
      "INSERT INTO pantry_items VALUES "
      "('p1', 'Milch', 1.5, 'l', 'Milchprodukte & Eier', 'Kühlschrank', '', "
      "'2026-12-24', '2026-11-01T10:00:00.000', '2026-11-01T10:00:00.000'), "
      "('p2', 'Spaghetti', 500, 'g', 'Sonstiges', 'Vorratsschrank', '', NULL, "
      "'2026-11-01T10:00:00.000', '2026-11-01T10:00:00.000'), "
      "('p3', 'Hafermix', 1, 'Packung', 'Sonstiges', 'Vorratsschrank', '', "
      "NULL, '2026-11-01T10:00:00.000', '2026-11-01T10:00:00.000')",
    );
    db.execute(
      "INSERT INTO shopping_items VALUES "
      "('s1', 'Tomaten', 3, 'Stück', 0, '2026-11-01T10:00:00.000', "
      "'2026-11-01T10:00:00.000'), "
      "('s2', 'Hafermix', 1, 'Packung', 0, '2026-11-01T10:00:00.000', "
      "'2026-11-01T10:00:00.000')",
    );
    db.execute(
      "INSERT INTO recipes VALUES ('r1', 'Kuchen', '', "
      '\'["Für den Teig:","250 g Mehl","Für die Füllung","500 g Quark",'
      '"Salz und Pfeffer"]\', \'[]\', 60, 12, \'[]\', 0)',
    );

    DatabaseSchema.migrate(db);

    expect(DatabaseSchema.versionOf(db), 3);
    final pantry = {
      for (final row in db.select('SELECT * FROM pantry_items')) row['id']: row,
    };
    expect(pantry['p1']!['department'], 'chilled');
    expect(pantry['p1']!['date_kind'], 'bestBefore');
    expect(pantry['p1']!['expiry_date'], '2026-12-24');
    expect(pantry['p1']!['restock_quantity'], 1.5);
    expect(pantry['p1']!['staple'], 0);
    expect(pantry['p2']!['department'], 'pantry');
    expect(pantry['p2']!['date_kind'], 'none');
    expect(pantry['p3']!['department'], 'other');

    final shopping = {
      for (final row in db.select('SELECT * FROM shopping_items'))
        row['id']: row['department'],
    };
    expect(shopping, {'s1': 'produce', 's2': 'other'});

    final recipe = db.select('SELECT * FROM recipes').single;
    expect(recipe['yield_count'], 12);
    expect(recipe['yield_unit'], 'portions');
    final entries = RecipeStorage.decodeIngredients(
      recipe['ingredients'] as String,
    );
    expect(entries.where((e) => e.isHeading).map((e) => e.text), [
      'Für den Teig',
      'Für die Füllung',
    ]);
    expect(entries.where((e) => !e.isHeading).map((e) => e.text), [
      '250 g Mehl',
      '500 g Quark',
      'Salz und Pfeffer',
    ]);
    expect(db.select('SELECT * FROM meal_plan'), isEmpty);
    expect(db.select('SELECT * FROM item_departments'), isEmpty);
  });

  test('Überschriften-Erkennung für Altdaten', () {
    expect(DatabaseSchema.looksLikeHeading('Teig:'), isTrue);
    expect(DatabaseSchema.looksLikeHeading('Für das Topping'), isTrue);
    expect(DatabaseSchema.looksLikeHeading('Salz'), isFalse);
    expect(DatabaseSchema.looksLikeHeading('2 EL Zucker:'), isFalse);
    expect(DatabaseSchema.looksLikeHeading('Für'), isFalse);
  });

  test('Datenbank aus neuerer App-Version wird nicht verändert', () {
    final db = sqlite3.openInMemory();
    addTearDown(db.close);
    db.execute('PRAGMA user_version = 99');
    expect(
      () => DatabaseSchema.migrate(db),
      throwsA(isA<SchemaTooNewException>()),
    );
    expect(DatabaseSchema.versionOf(db), 99);
  });

  test('kaputter Altdatensatz blockiert die Übernahme nicht', () async {
    // Altdatei mit fehlenden Pflichtspalten und einem Datensatz ohne Namen.
    final broken = sqlite3.open(p.join(directory.path, 'foodlog_pantry.db'));
    broken.execute(
      'CREATE TABLE pantry_items (id TEXT PRIMARY KEY, name TEXT)',
    );
    broken.execute("INSERT INTO pantry_items VALUES ('x', NULL)");
    broken.execute("INSERT INTO pantry_items VALUES ('y', 'Reis')");
    broken.close();
    final recipes = sqlite3.open(p.join(directory.path, 'foodlog_recipes.db'));
    recipes.execute(
      'CREATE TABLE recipes (id TEXT PRIMARY KEY, title TEXT, '
      'ingredients TEXT, steps TEXT, folder_ids TEXT)',
    );
    recipes.execute(
      "INSERT INTO recipes VALUES ('r1', 'Suppe', 'Wasser\nSalz', "
      "'{kaputt', '[\"f1\",\"f2\"]')",
    );
    recipes.close();

    final database = AppDatabase.openInDirectory(directory.path);
    addTearDown(database.close);

    final items = database.db.select('SELECT id, name, unit FROM pantry_items');
    expect(items.map((row) => row['name']), ['Reis']);
    final storage = RecipeStorage(opener: () async => database);
    await storage.initialize();
    final recipe = storage.getRecipes().single;
    expect(recipe.ingredients.map((entry) => entry.text), ['Wasser', 'Salz']);
    expect(recipe.steps, ['{kaputt']);
    expect(recipe.folderIds, ['f1', 'f2']);
    expect(
      File(p.join(directory.path, 'foodlog_pantry.db.backup')).existsSync(),
      isTrue,
    );
  });

  test('unlesbare Altdatei wird umbenannt und übersprungen', () {
    final path = p.join(directory.path, 'foodlog_recipes.db');
    File(path).writeAsStringSync('keine Datenbank, sondern Text' * 100);
    File('$path-wal').writeAsStringSync('alt');

    final database = AppDatabase.openInDirectory(directory.path);
    addTearDown(database.close);

    expect(DatabaseSchema.versionOf(database.db), 3);
    expect(File(path).existsSync(), isFalse);
    expect(File('$path.defekt').existsSync(), isTrue);
    expect(File('$path.defekt-wal').existsSync(), isTrue);
  });

  test('verwaiste Begleitdateien der Altdateien werden mit umbenannt', () {
    _createLegacyFiles(directory.path, photoPath: 'recipe_photos/a.jpg');
    final pantry = p.join(directory.path, 'foodlog_pantry.db');
    File('$pantry-shm').writeAsBytesSync(const []);

    final database = AppDatabase.openInDirectory(directory.path);
    addTearDown(database.close);

    expect(File('$pantry-shm').existsSync(), isFalse);
    expect(File('$pantry.backup-shm').existsSync(), isTrue);
  });

  test('Rezept in mehreren Ordnern bleibt in allen Ordnern', () async {
    _createLegacyFiles(directory.path, photoPath: 'recipe_photos/a.jpg');
    final legacy = sqlite3.open(p.join(directory.path, 'foodlog_recipes.db'));
    legacy.execute("INSERT INTO recipe_folders VALUES ('f2', 'Schnell', NULL)");
    legacy.execute('''UPDATE recipes SET folder_ids = '["f1","f2"]' ''');
    legacy.close();

    final database = AppDatabase.openInDirectory(directory.path);
    addTearDown(database.close);
    final storage = RecipeStorage(opener: () async => database);
    await storage.initialize();
    expect(storage.getRecipes().single.folderIds, ['f1', 'f2']);
  });

  test('neuere Datenbank meldet sich verständlich', () {
    final db = sqlite3.open(p.join(directory.path, AppDatabase.fileName));
    db.execute('PRAGMA user_version = 99');
    db.close();
    expect(
      () => AppDatabase.openInDirectory(directory.path),
      throwsA(isA<SchemaTooNewException>()),
    );
  });

  test('Überschriften nur ohne Ziffern und kurz', () {
    expect(
      DatabaseSchema.looksLikeHeading('Für den Teig: 200 g Mehl'),
      isFalse,
    );
    expect(DatabaseSchema.looksLikeHeading('Salz:'), isFalse);
    expect(DatabaseSchema.looksLikeHeading('Für den Teig:'), isTrue);
    expect(
      DatabaseSchema.looksLikeHeading('Zum Bestreuen nach dem Backen etwas:'),
      isFalse,
    );
    expect(DatabaseSchema.looksLikeHeading('Für die 2 Böden'), isFalse);
  });
}
