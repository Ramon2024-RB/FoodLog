import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/app_database.dart';
import 'package:foodlog/data/backup_service.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/data/photo_files.dart';
import 'package:foodlog/data/recipe_storage.dart';
import 'package:foodlog/data/schema.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;

import '../support/fixtures.dart';

void main() {
  late Directory directory;
  late Directory exports;
  late AppDatabase database;
  late BackupService service;

  RecipeStorage storageFor(AppDatabase db) =>
      RecipeStorage(opener: () async => db);

  File photo(String name) =>
      File(p.join(directory.path, PhotoFiles.directoryName, name));

  String exportPath(String name) => p.join(exports.path, name);

  /// Erstellt ein Backup des aktuellen Stands und liefert den Pfad.
  String backup({
    Map<String, Object?> settings = const {},
    DateTime? now,
    String name = 'backup.foodlog',
  }) {
    final path = exportPath(name);
    service.createFile(database, path, settings: settings, now: now);
    return path;
  }

  /// Schreibt ein Archiv mit [files] (Name → Inhalt) als Backup-Datei.
  String archiveWith(
    Map<String, List<int>> files, {
    String name = 'x.foodlog',
  }) {
    final archive = Archive();
    for (final entry in files.entries) {
      archive.addFile(ArchiveFile.bytes(entry.key, entry.value));
    }
    final path = exportPath(name);
    File(path).writeAsBytesSync(ZipEncoder().encodeBytes(archive));
    return path;
  }

  List<int> manifest({int schema = 3}) => utf8.encode(
    jsonEncode({
      'format': BackupService.formatName,
      'formatVersion': 1,
      'schemaVersion': schema,
    }),
  );

  List<int> databaseBytes() {
    final path = exportPath('kopie.db');
    database.copyTo(path);
    return File(path).readAsBytesSync();
  }

  /// Backup, dessen Datenbank vorher mit [change] verändert wird.
  String backupWithChangedDatabase(void Function(sqlite.Database db) change) {
    final temp = Directory(p.join(exports.path, 'db'))..createSync();
    final path = p.join(temp.path, 'foodlog.db');
    database.copyTo(path);
    final db = sqlite.sqlite3.open(path);
    change(db);
    db.close();
    return archiveWith({
      'manifest.json': manifest(),
      'foodlog.db': File(path).readAsBytesSync(),
    });
  }

  Matcher backupError(Object message) => throwsA(
    isA<BackupException>().having((error) => error.message, 'message', message),
  );

  Directory workDirectory() => Directory(p.join(directory.path, '.restore'));

  List<FileSystemEntity> leftovers() =>
      workDirectory().existsSync() ? workDirectory().listSync() : const [];

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('foodlog_backup_test_');
    exports = Directory.systemTemp.createTempSync('foodlog_backup_export_');
    database = AppDatabase.openInDirectory(directory.path);
    service = BackupService(
      directoryPath: directory.path,
      safetyDirectoryPath: p.join(directory.path, 'safety_copies'),
    );
    final recipes = storageFor(database);
    await recipes.initialize();
    recipes.saveRecipe(recipe(['250 g Mehl'], id: 'kuchen', title: 'Kuchen'));
    photo('kuchen.jpg')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);
  });

  tearDown(() {
    database.close();
    directory.deleteSync(recursive: true);
    exports.deleteSync(recursive: true);
  });

  test('Backup und Wiederherstellen ergeben den gesicherten Stand', () async {
    final path = backup(
      settings: {'appearance': 'dark'},
      now: DateTime.utc(2026, 12, 10, 9),
    );

    // Nach dem Backup ändert sich der Stand.
    final recipes = storageFor(database);
    await recipes.initialize();
    recipes.saveRecipe(recipe(['1 Ei'], id: 'neu', title: 'Neu'));
    await recipes.deleteRecipe('kuchen');
    photo('kuchen.jpg').deleteSync();
    photo('neu.jpg').writeAsBytesSync([9]);

    final contents = service.read(path);
    expect(contents.schemaVersion, DatabaseSchema.currentVersion);
    expect(contents.recipeCount, 1);
    expect(contents.settings, {'appearance': 'dark'});
    expect(contents.photoNames, ['kuchen.jpg']);
    expect(contents.createdAt, DateTime.utc(2026, 12, 10, 9).toLocal());

    database = await service.restore(
      contents,
      current: database,
      settings: const {},
    );
    final restored = storageFor(database);
    await restored.initialize();
    expect(restored.getRecipes().map((item) => item.title), ['Kuchen']);
    expect(photo('kuchen.jpg').readAsBytesSync(), [1, 2, 3]);
    expect(photo('neu.jpg').existsSync(), isFalse);
    // Arbeitsdateien sind aufgeräumt.
    expect(leftovers(), isEmpty);
  });

  test(
    'Ergibt-Einheiten Brot und Blech überstehen Backup und Wiederherstellen',
    () async {
      final recipes = storageFor(database);
      await recipes.initialize();
      recipes.saveRecipe(
        recipe(
          ['1 kg Mehl'],
          id: 'brot',
          title: 'Brot',
          yieldUnit: YieldUnit.bread,
        ),
      );
      recipes.saveRecipe(
        recipe(
          ['500 g Pflaumen'],
          id: 'blech',
          title: 'Pflaumenkuchen',
          yieldCount: 1,
          yieldUnit: YieldUnit.tray,
        ),
      );
      final path = backup();
      // Nach dem Backup ändert sich die Einheit.
      recipes.saveRecipe(recipe(['1 kg Mehl'], id: 'brot', title: 'Brot'));

      database = await service.restore(
        service.read(path),
        current: database,
        settings: const {},
      );
      final restored = storageFor(database);
      await restored.initialize();
      expect(restored.getRecipe('brot')!.yieldUnit, YieldUnit.bread);
      expect(restored.getRecipe('brot')!.yieldText, '2 Brote');
      expect(restored.getRecipe('blech')!.yieldUnit, YieldUnit.tray);
      expect(restored.getRecipe('blech')!.yieldText, '1 Blech');
    },
  );

  test('Vor dem Wiederherstellen entsteht eine Sicherheitskopie', () async {
    final contents = service.read(backup());
    final recipes = storageFor(database);
    await recipes.initialize();
    recipes.saveRecipe(recipe(['1 Ei'], id: 'neu', title: 'Neu'));

    database = await service.restore(
      contents,
      current: database,
      settings: const {'appearance': 'light'},
    );

    final copies = service.safetyCopies();
    expect(copies, hasLength(1));
    final safety = service.read(copies.single.file.path);
    addTearDown(safety.discard);
    expect(safety.recipeCount, 2);
    expect(safety.settings, {'appearance': 'light'});
  });

  test('Es bleiben höchstens drei Sicherheitskopien', () {
    for (var i = 0; i < 5; i++) {
      service.createSafetyCopy(
        database,
        settings: const {},
        now: DateTime.utc(2026, 12, 10, 9, i),
      );
    }
    final copies = service.safetyCopies();
    expect(copies, hasLength(3));
    expect(copies.first.createdAt, DateTime.utc(2026, 12, 10, 9, 4).toLocal());
  });

  test('Backup aus einer neueren Version wird abgelehnt', () {
    final path = backup();
    final archive = ZipDecoder().decodeBytes(File(path).readAsBytesSync());
    final changed = Archive();
    for (final file in archive.files) {
      if (file.name == 'manifest.json') {
        final manifest =
            jsonDecode(utf8.decode(file.content)) as Map<String, Object?>;
        manifest['schemaVersion'] = DatabaseSchema.currentVersion + 1;
        changed.addFile(ArchiveFile.string(file.name, jsonEncode(manifest)));
      } else {
        changed.addFile(ArchiveFile.bytes(file.name, file.content));
      }
    }
    File(path).writeAsBytesSync(ZipEncoder().encodeBytes(changed));
    expect(() => service.read(path), backupError(contains('neueren FoodLog')));
    expect(leftovers().whereType<Directory>(), isEmpty);
  });

  test('Fremde oder beschädigte Dateien werden verständlich abgelehnt', () {
    final path = exportPath('kein.foodlog');
    File(path).writeAsStringSync('kein Backup');
    expect(
      () => service.read(path),
      backupError('Die Datei ist kein FoodLog-Backup.'),
    );
  });

  group('Prüfung der gesicherten Datenbank', () {
    test('fehlende Tabelle wird abgelehnt', () {
      final path = backupWithChangedDatabase(
        (db) => db.execute('DROP TABLE meal_plan'),
      );
      expect(() => service.read(path), backupError(contains('beschädigt')));
    });

    test('fehlende oder zusätzliche Spalten werden abgelehnt', () {
      final extra = backupWithChangedDatabase(
        (db) => db.execute('ALTER TABLE recipes ADD COLUMN fremd TEXT'),
      );
      expect(() => service.read(extra), backupError(contains('beschädigt')));
    });

    test('fremde Tabelle wird abgelehnt', () {
      final path = backupWithChangedDatabase(
        (db) => db.execute('CREATE TABLE fremd (x TEXT)'),
      );
      expect(() => service.read(path), backupError(contains('beschädigt')));
    });

    test('Trigger und Views werden abgelehnt', () {
      final trigger = backupWithChangedDatabase(
        (db) => db.execute(
          'CREATE TRIGGER t AFTER INSERT ON recipes BEGIN '
          'DELETE FROM pantry_items; END',
        ),
      );
      expect(() => service.read(trigger), backupError(contains('beschädigt')));
      Directory(p.join(exports.path, 'db')).deleteSync(recursive: true);
      final view = backupWithChangedDatabase(
        (db) => db.execute('CREATE VIEW v AS SELECT * FROM recipes'),
      );
      expect(() => service.read(view), backupError(contains('beschädigt')));
    });

    test('erwartete Tabellen gelten je Schemaversion', () {
      expect(
        DatabaseSchema.expectedTables(1).keys,
        isNot(contains('meal_plan')),
      );
      expect(DatabaseSchema.expectedTables(1)['recipes'], contains('servings'));
      expect(
        DatabaseSchema.expectedTables(3)['recipes'],
        contains('yield_count'),
      );
    });
  });

  test('Unlesbare Daten im Backup: bisheriger Stand bleibt erhalten', () async {
    // Die Struktur stimmt, aber die App kann das Rezept nicht lesen.
    final path = backupWithChangedDatabase(
      (db) => db.execute("UPDATE recipes SET steps = 'kein JSON'"),
    );
    final contents = service.read(path);

    await expectLater(
      service.restore(contents, current: database, settings: const {}),
      throwsA(isA<BackupException>()),
    );

    database = AppDatabase.openInDirectory(directory.path);
    final recipes = storageFor(database);
    await recipes.initialize();
    expect(recipes.getRecipes().map((item) => item.title), ['Kuchen']);
    expect(photo('kuchen.jpg').readAsBytesSync(), [1, 2, 3]);
    expect(leftovers(), isEmpty);
    expect(service.safetyCopies(), hasLength(1));
  });

  test('Wiederherstellen gelingt auch ohne lesbare Datenbank', () async {
    final contents = service.read(backup());
    database.close();
    // Die Datenbank stammt angeblich aus einer neueren Version und lässt
    // sich daher nicht öffnen.
    final db = sqlite.sqlite3.open(p.join(directory.path, 'foodlog.db'));
    db.execute('PRAGMA user_version = 99');
    db.close();
    expect(
      () => AppDatabase.openInDirectory(directory.path),
      throwsA(isA<SchemaTooNewException>()),
    );

    database = await service.restore(
      contents,
      current: null,
      settings: const {},
      now: DateTime.utc(2026, 12, 10, 9),
    );

    expect(DatabaseSchema.versionOf(database.db), 3);
    final raw = service.rawSafetyCopies();
    expect(raw, hasLength(1));
    final copied = sqlite.sqlite3.open(p.join(raw.single.path, 'foodlog.db'));
    addTearDown(copied.close);
    expect(DatabaseSchema.versionOf(copied), 99);
    expect(
      File(p.join(raw.single.path, PhotoFiles.directoryName, 'kuchen.jpg'))
          .readAsBytesSync(),
      [1, 2, 3],
    );
  });

  test('Zu große Einträge werden nicht entpackt (ZIP-Bombe)', () {
    service = BackupService(
      directoryPath: directory.path,
      safetyDirectoryPath: p.join(directory.path, 'safety_copies'),
      limits: const BackupLimits(photoBytes: 1000),
    );
    final path = archiveWith({
      'manifest.json': manifest(),
      'foodlog.db': databaseBytes(),
      // Gut komprimierbar: klein im Archiv, groß entpackt.
      'recipe_photos/gross.jpg': List.filled(1000000, 0),
    });
    expect(
      () => service.read(path),
      backupError(contains('ungewöhnlich groß')),
    );
    expect(leftovers().whereType<Directory>(), isEmpty);
  });

  test('Gesamtgröße ist begrenzt', () {
    service = BackupService(
      directoryPath: directory.path,
      safetyDirectoryPath: p.join(directory.path, 'safety_copies'),
      limits: const BackupLimits(totalBytes: 1000),
    );
    expect(
      () => service.read(backup()),
      backupError(contains('ungewöhnlich groß')),
    );
  });

  test('Abgebrochenes Wiederherstellen hinterlässt keine Arbeitsdateien', () {
    service.read(backup());
    expect(leftovers(), isNotEmpty);
    service.discardStaleStaging();
    expect(leftovers(), isEmpty);
  });

  test('Speicherklassen öffnen nach dem Schließen neu', () async {
    var opened = 0;
    late AppDatabase latest;
    final storage = RecipeStorage(
      opener: () async {
        opened++;
        return latest = AppDatabase.openInDirectory(directory.path);
      },
    );
    await storage.initialize();
    latest.close();
    expect(storage.getRecipes, throwsStateError);
    await storage.initialize();
    expect(opened, 2);
    expect(storage.getRecipes(), hasLength(1));
    latest.close();
  });

  test('Gemeinsame Datenbank wird nach dem Schließen neu geöffnet', () async {
    AppDatabase.useDirectory(directory.path);
    final first = await AppDatabase.shared();
    first.close();
    final second = await AppDatabase.shared();
    expect(identical(first, second), isFalse);
    expect(second.isOpen, isTrue);
    second.close();
  });
}
