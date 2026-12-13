import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/features/backup/backup_service.dart';
import 'package:foodlog/features/recipes/recipe_photo_path.dart';
import 'package:path/path.dart' as p;

List<int> _sqliteBytes(String marker) => [
  ...ascii.encode('SQLite format 3\u0000'),
  ...utf8.encode(marker),
];

List<int> _zip(Map<String, List<int>> files) {
  final archive = Archive();
  files.forEach(
    (name, bytes) => archive.addFile(ArchiveFile.bytes(name, bytes)),
  );
  return ZipEncoder().encode(archive);
}

List<int> _manifest({String format = BackupService.format, int version = 1}) =>
    utf8.encode(jsonEncode({'format': format, 'formatVersion': version}));

void main() {
  late Directory documents;

  setUp(() {
    documents = Directory.systemTemp.createTempSync('foodlog_backup_test');
  });

  tearDown(() {
    documents.deleteSync(recursive: true);
  });

  void writeData(String marker) {
    File(p.join(documents.path, 'foodlog_recipes.db'))
        .writeAsBytesSync(_sqliteBytes('rezepte-$marker'));
    File(p.join(documents.path, 'foodlog_pantry.db'))
        .writeAsBytesSync(_sqliteBytes('vorrat-$marker'));
    Directory(p.join(documents.path, recipePhotoFolder)).createSync();
    File(p.join(documents.path, recipePhotoFolder, 'bild.jpg'))
        .writeAsStringSync('foto-$marker');
  }

  test('Sicherung enthält Datenbanken und Fotos und lässt sich lesen', () {
    writeData('a');

    final contents = BackupService.parse(
      BackupService.createArchive(documents, now: DateTime.utc(2026, 12, 13)),
    );

    expect(
      contents.databases.keys,
      unorderedEquals(['foodlog_recipes.db', 'foodlog_pantry.db']),
    );
    expect(contents.photos.keys, ['bild.jpg']);
    expect(contents.createdAt, DateTime.utc(2026, 12, 13).toLocal());
  });

  test('Einspielen ersetzt alle bisherigen Daten', () async {
    writeData('alt');
    final backup = BackupService.createArchive(documents);

    writeData('neu');
    File(p.join(documents.path, recipePhotoFolder, 'zusatz.jpg'))
        .writeAsStringSync('weg');
    File(p.join(documents.path, 'foodlog_pantry.db-wal'))
        .writeAsStringSync('x');

    await BackupService.restore(BackupService.parse(backup), documents);

    expect(
      File(p.join(documents.path, 'foodlog_recipes.db')).readAsBytesSync(),
      _sqliteBytes('rezepte-alt'),
    );
    expect(
      Directory(p.join(documents.path, recipePhotoFolder))
          .listSync()
          .map((e) => p.basename(e.path)),
      ['bild.jpg'],
    );
    expect(
      File(p.join(documents.path, 'foodlog_pantry.db-wal')).existsSync(),
      isFalse,
    );
    expect(
      Directory(p.join(documents.path, '.foodlog_restore')).existsSync(),
      isFalse,
    );
    expect(
      Directory(p.join(documents.path, '.foodlog_previous')).existsSync(),
      isFalse,
    );
  });

  test('Ohne Daten wird keine leere Sicherung erstellt', () {
    expect(
      () => BackupService.createArchive(documents),
      throwsA(isA<BackupException>()),
    );
  });

  test('Fremde ZIP-Dateien werden abgelehnt', () {
    expect(
      () => BackupService.parse(
        _zip({
          'manifest.json': _manifest(format: 'anderes-format'),
          'foodlog_recipes.db': _sqliteBytes('x'),
        }),
      ),
      throwsA(isA<BackupException>()),
    );
    expect(
      () => BackupService.parse([1, 2, 3]),
      throwsA(isA<BackupException>()),
    );
  });

  test('Pfade außerhalb des Fotoordners werden abgelehnt', () {
    expect(
      () => BackupService.parse(
        _zip({
          'manifest.json': _manifest(),
          'foodlog_recipes.db': _sqliteBytes('x'),
          'recipe_photos/../../boese.db': [1],
        }),
      ),
      throwsA(isA<BackupException>()),
    );
  });

  test('Beschädigte Datenbanken werden abgelehnt', () {
    expect(
      () => BackupService.parse(
        _zip({
          'manifest.json': _manifest(),
          'foodlog_recipes.db': utf8.encode('keine Datenbank'),
        }),
      ),
      throwsA(isA<BackupException>()),
    );
  });

  test('Sicherungen neuerer Versionen werden abgelehnt', () {
    expect(
      () => BackupService.parse(
        _zip({
          'manifest.json': _manifest(version: 2),
          'foodlog_recipes.db': _sqliteBytes('x'),
        }),
      ),
      throwsA(isA<BackupException>()),
    );
  });

  group('resolveRecipePhotoPath', () {
    test('rechnet alte App-Ordner auf den aktuellen um', () {
      expect(
        resolveRecipePhotoPath(
          '/var/mobile/Containers/Data/Application/ALT/Documents/recipe_photos/a.jpg',
          '/neu/Documents',
        ),
        p.join('/neu/Documents', 'recipe_photos', 'a.jpg'),
      );
    });

    test('lässt fremde Pfade unverändert', () {
      expect(resolveRecipePhotoPath('/tmp/a.jpg', '/neu'), '/tmp/a.jpg');
    });
  });
}
