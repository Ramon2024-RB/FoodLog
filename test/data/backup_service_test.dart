import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/app_database.dart';
import 'package:foodlog/data/backup_service.dart';
import 'package:foodlog/data/photo_files.dart';
import 'package:foodlog/data/recipe_storage.dart';
import 'package:foodlog/data/schema.dart';
import 'package:path/path.dart' as p;

import '../support/fixtures.dart';

void main() {
  late Directory directory;
  late AppDatabase database;
  late BackupService service;

  RecipeStorage storageFor(AppDatabase db) =>
      RecipeStorage(opener: () async => db);

  File photo(String name) =>
      File(p.join(directory.path, PhotoFiles.directoryName, name));

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('foodlog_backup_test_');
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
  });

  test('Backup und Wiederherstellen ergeben den gesicherten Stand', () async {
    final bytes = service.create(
      database,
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

    final contents = service.read(bytes);
    expect(contents.schemaVersion, DatabaseSchema.currentVersion);
    expect(contents.recipeCount, 1);
    expect(contents.settings, {'appearance': 'dark'});
    expect(contents.photos.keys, ['kuchen.jpg']);
    expect(contents.createdAt, DateTime.utc(2026, 12, 10, 9).toLocal());

    database = service.restore(contents, current: database, settings: const {});
    final restored = storageFor(database);
    await restored.initialize();
    expect(restored.getRecipes().map((item) => item.title), ['Kuchen']);
    expect(photo('kuchen.jpg').readAsBytesSync(), [1, 2, 3]);
    expect(photo('neu.jpg').existsSync(), isFalse);
  });

  test('Vor dem Wiederherstellen entsteht eine Sicherheitskopie', () async {
    final backup = service.read(service.create(database, settings: const {}));
    final recipes = storageFor(database);
    await recipes.initialize();
    recipes.saveRecipe(recipe(['1 Ei'], id: 'neu', title: 'Neu'));

    database = service.restore(
      backup,
      current: database,
      settings: const {'appearance': 'light'},
    );

    final copies = service.safetyCopies();
    expect(copies, hasLength(1));
    final safety = service.read(copies.single.file.readAsBytesSync());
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
    final bytes = service.create(database, settings: const {});
    final archive = ZipDecoder().decodeBytes(bytes);
    final changed = Archive();
    for (final file in archive.files) {
      if (file.name == 'manifest.json') {
        final manifest =
            jsonDecode(utf8.decode(file.content)) as Map<String, Object?>;
        manifest['schemaVersion'] = DatabaseSchema.currentVersion + 1;
        changed.addFile(ArchiveFile.string(file.name, jsonEncode(manifest)));
      } else {
        changed.addFile(file);
      }
    }
    expect(
      () => service.read(ZipEncoder().encodeBytes(changed)),
      throwsA(
        isA<BackupException>().having(
          (error) => error.message,
          'message',
          contains('neueren FoodLog-Version'),
        ),
      ),
    );
  });

  test('Fremde oder beschädigte Dateien werden verständlich abgelehnt', () {
    expect(
      () => service.read(Uint8List.fromList(utf8.encode('kein Backup'))),
      throwsA(
        isA<BackupException>().having(
          (error) => error.message,
          'message',
          'Die Datei ist kein FoodLog-Backup.',
        ),
      ),
    );
  });
}
