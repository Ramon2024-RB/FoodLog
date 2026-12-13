import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

import '../recipes/recipe_photo_path.dart';

/// Fehler beim Lesen oder Einspielen einer Datensicherung.
class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Inhalt einer geprüften Datensicherung.
class BackupContents {
  const BackupContents({
    required this.createdAt,
    required this.databases,
    required this.photos,
  });

  /// Zeitpunkt der Sicherung, sofern im Manifest angegeben.
  final DateTime? createdAt;

  /// Datenbankdateien nach Dateiname.
  final Map<String, List<int>> databases;

  /// Rezeptfotos nach Dateiname.
  final Map<String, List<int>> photos;
}

/// Erstellt und liest FoodLog-Datensicherungen (ZIP-Dateien).
///
/// Eine Sicherung enthält die Datenbanken für Rezepte und Vorrat
/// (inklusive Einkaufsliste) sowie alle Rezeptfotos.
abstract final class BackupService {
  static const String format = 'foodlog-backup';
  static const int formatVersion = 1;
  static const String manifestName = 'manifest.json';
  static const String fileExtension = 'zip';

  /// Alle Datenbanken, die FoodLog im Dokumentenordner anlegt.
  static const List<String> databaseFiles = [
    'foodlog_recipes.db',
    'foodlog_pantry.db',
  ];

  static const List<String> _databaseCompanions = ['-wal', '-shm', '-journal'];

  static final List<int> _sqliteHeader = ascii.encode('SQLite format 3\u0000');

  /// Vorschlag für den Dateinamen, z. B. `FoodLog-Backup-2026-12-13.zip`.
  static String suggestedFileName(DateTime now) {
    final date =
        '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    return 'FoodLog-Backup-$date.$fileExtension';
  }

  /// Packt Datenbanken und Rezeptfotos aus [documents] in eine ZIP-Datei.
  static List<int> createArchive(Directory documents, {DateTime? now}) {
    final archive = Archive();
    var databaseCount = 0;
    var photoCount = 0;

    for (final name in databaseFiles) {
      final file = File(p.join(documents.path, name));
      if (file.existsSync()) {
        final bytes = file.readAsBytesSync();
        archive.addFile(ArchiveFile.bytes(name, bytes));
        databaseCount++;
      }
    }

    final photoDirectory = Directory(p.join(documents.path, recipePhotoFolder));
    if (photoDirectory.existsSync()) {
      for (final entity in photoDirectory.listSync()) {
        if (entity is File) {
          final name = p.basename(entity.path);
          archive.addFile(
            ArchiveFile.bytes(
              '$recipePhotoFolder/$name',
              entity.readAsBytesSync(),
            ),
          );
          photoCount++;
        }
      }
    }

    if (databaseCount == 0) {
      throw const BackupException('Es sind noch keine Daten vorhanden.');
    }

    final manifest = jsonEncode({
      'format': format,
      'formatVersion': formatVersion,
      'createdAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
      'databases': databaseCount,
      'photos': photoCount,
    });
    archive.addFile(ArchiveFile.string(manifestName, manifest));

    return ZipEncoder().encode(archive);
  }

  /// Liest und prüft eine Sicherung, ohne etwas zu verändern.
  static BackupContents parse(List<int> bytes) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } on Object {
      throw const BackupException('Die Datei ist keine gültige ZIP-Datei.');
    }

    final manifestFile = archive.findFile(manifestName);
    if (manifestFile == null) {
      throw const BackupException('Die Datei ist keine FoodLog-Sicherung.');
    }

    final Object? manifest;
    try {
      manifest = jsonDecode(utf8.decode(manifestFile.content));
    } on Object {
      throw const BackupException('Die Sicherung ist beschädigt.');
    }
    if (manifest is! Map || manifest['format'] != format) {
      throw const BackupException('Die Datei ist keine FoodLog-Sicherung.');
    }
    final version = manifest['formatVersion'];
    if (version is! int || version > formatVersion) {
      throw const BackupException(
        'Die Sicherung stammt aus einer neueren FoodLog-Version.',
      );
    }

    final databases = <String, List<int>>{};
    final photos = <String, List<int>>{};

    for (final entry in archive.files) {
      if (!entry.isFile || entry.name == manifestName) {
        continue;
      }
      final name = entry.name.replaceAll('\\', '/');

      if (databaseFiles.contains(name)) {
        final content = entry.content;
        if (!_hasSqliteHeader(content)) {
          throw BackupException('Die Datenbank „$name“ ist beschädigt.');
        }
        databases[name] = content;
        continue;
      }

      const prefix = '$recipePhotoFolder/';
      if (name.startsWith(prefix)) {
        final fileName = name.substring(prefix.length);
        if (!_isSafeFileName(fileName)) {
          throw const BackupException(
            'Die Sicherung enthält ungültige Dateinamen.',
          );
        }
        photos[fileName] = entry.content;
        continue;
      }

      throw const BackupException('Die Sicherung enthält unbekannte Dateien.');
    }

    if (databases.isEmpty) {
      throw const BackupException('Die Sicherung enthält keine Daten.');
    }

    final createdAt = manifest['createdAt'];
    return BackupContents(
      createdAt: createdAt is String
          ? DateTime.tryParse(createdAt)?.toLocal()
          : null,
      databases: databases,
      photos: photos,
    );
  }

  /// Ersetzt alle FoodLog-Daten in [documents] durch [contents].
  ///
  /// Darf nur aufgerufen werden, während keine Datenbank geöffnet ist.
  /// Die neuen Dateien werden zuerst vollständig in einen Zwischenordner
  /// geschrieben. Schlägt das Austauschen fehl, bleiben die bisherigen
  /// Daten erhalten.
  static Future<void> restore(
    BackupContents contents,
    Directory documents,
  ) async {
    final staging = Directory(p.join(documents.path, '.foodlog_restore'));
    final previous = Directory(p.join(documents.path, '.foodlog_previous'));
    for (final directory in [staging, previous]) {
      if (directory.existsSync()) {
        await directory.delete(recursive: true);
      }
    }

    // 1. Neue Daten vollständig in den Zwischenordner schreiben.
    final stagedPhotos = Directory(p.join(staging.path, recipePhotoFolder));
    await stagedPhotos.create(recursive: true);
    for (final entry in contents.databases.entries) {
      await File(p.join(staging.path, entry.key))
          .writeAsBytes(entry.value, flush: true);
    }
    for (final entry in contents.photos.entries) {
      await File(p.join(stagedPhotos.path, entry.key))
          .writeAsBytes(entry.value, flush: true);
    }

    // 2. Bisherige Daten beiseitelegen.
    await previous.create();
    final moved = <String>[];
    try {
      for (final name in [
        for (final database in databaseFiles) ...[
          database,
          for (final suffix in _databaseCompanions) '$database$suffix',
        ],
        recipePhotoFolder,
      ]) {
        final source = p.join(documents.path, name);
        final type = FileSystemEntity.typeSync(source);
        if (type == FileSystemEntityType.notFound) {
          continue;
        }
        final target = p.join(previous.path, name);
        if (type == FileSystemEntityType.directory) {
          await Directory(source).rename(target);
        } else {
          await File(source).rename(target);
        }
        moved.add(name);
      }

      // 3. Neue Daten an ihren Platz bringen.
      for (final name in contents.databases.keys) {
        await File(p.join(staging.path, name))
            .rename(p.join(documents.path, name));
      }
      await stagedPhotos.rename(p.join(documents.path, recipePhotoFolder));
    } on Object {
      await _rollBack(documents, previous, moved);
      rethrow;
    }

    await previous.delete(recursive: true);
    if (staging.existsSync()) {
      await staging.delete(recursive: true);
    }
  }

  static Future<void> _rollBack(
    Directory documents,
    Directory previous,
    List<String> moved,
  ) async {
    final restoredNames = [...databaseFiles, recipePhotoFolder];
    for (final name in restoredNames) {
      final path = p.join(documents.path, name);
      final type = FileSystemEntity.typeSync(path);
      if (type == FileSystemEntityType.directory) {
        await Directory(path).delete(recursive: true);
      } else if (type == FileSystemEntityType.file) {
        await File(path).delete();
      }
    }
    for (final name in moved) {
      final source = p.join(previous.path, name);
      final target = p.join(documents.path, name);
      if (FileSystemEntity.isDirectorySync(source)) {
        await Directory(source).rename(target);
      } else {
        await File(source).rename(target);
      }
    }
  }

  static bool _hasSqliteHeader(List<int> bytes) {
    if (bytes.length < _sqliteHeader.length) {
      return false;
    }
    for (var i = 0; i < _sqliteHeader.length; i++) {
      if (bytes[i] != _sqliteHeader[i]) {
        return false;
      }
    }
    return true;
  }

  static bool _isSafeFileName(String name) {
    return name.isNotEmpty &&
        !name.contains('/') &&
        name != '.' &&
        name != '..' &&
        !name.startsWith('.');
  }
}
