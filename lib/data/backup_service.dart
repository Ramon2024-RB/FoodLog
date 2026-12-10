import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;

import 'app_database.dart';
import 'photo_files.dart';
import 'schema.dart';

/// Fehler beim Sichern oder Wiederherstellen mit einer verständlichen
/// Meldung für die Anzeige.
class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Gelesener und geprüfter Inhalt einer Backup-Datei.
class BackupContents {
  const BackupContents({
    required this.createdAt,
    required this.schemaVersion,
    required this.database,
    required this.photos,
    required this.settings,
    required this.recipeCount,
  });

  final DateTime? createdAt;

  /// Schemaversion der gesicherten Datenbank.
  final int schemaVersion;
  final Uint8List database;

  /// Fotodateien: Dateiname → Inhalt.
  final Map<String, Uint8List> photos;
  final Map<String, Object?> settings;
  final int recipeCount;
}

/// Automatische Sicherheitskopie vor dem Wiederherstellen.
class SafetyCopy {
  const SafetyCopy({required this.file, required this.createdAt});

  final File file;

  /// Zeitpunkt in lokaler Zeit.
  final DateTime createdAt;
}

/// Backups als `.foodlog`-Datei: ein ZIP-Archiv mit Datenbank, Fotos und
/// Einstellungen.
///
/// Aufbau: `manifest.json` (Format, Version, Schema, Datum),
/// `foodlog.db` (Kopie per `VACUUM INTO`), `recipe_photos/…` und
/// `settings.json`. Backups sind nicht verschlüsselt.
class BackupService {
  BackupService({
    required this.directoryPath,
    required this.safetyDirectoryPath,
    this.keepSafetyCopies = 3,
  });

  static const String formatName = 'foodlog-backup';
  static const int formatVersion = 1;
  static const String fileExtension = 'foodlog';
  static const String mimeType = 'application/zip';

  static const String _manifestName = 'manifest.json';
  static const String _databaseName = 'foodlog.db';
  static const String _settingsName = 'settings.json';
  static const String _safetyPrefix = 'sicherheitskopie-';

  /// Verzeichnis mit Datenbank und Fotos (Dokumente-Ordner der App).
  final String directoryPath;

  /// Ablage der automatischen Sicherheitskopien.
  final String safetyDirectoryPath;
  final int keepSafetyCopies;

  /// Vorgeschlagener Dateiname, z. B. „FoodLog-Backup-2026-12-10.foodlog“.
  static String suggestedFileName(DateTime date) =>
      'FoodLog-Backup-${_date(date)}.$fileExtension';

  static String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// Erstellt ein Backup des aktuellen Stands.
  Uint8List create(
    AppDatabase database, {
    required Map<String, Object?> settings,
    DateTime? now,
  }) {
    final temp = Directory.systemTemp.createTempSync('foodlog_backup_');
    try {
      final copyPath = p.join(temp.path, _databaseName);
      database.copyTo(copyPath);
      final archive = Archive();
      final photoDirectory = Directory(
        p.join(directoryPath, PhotoFiles.directoryName),
      );
      final photos = photoDirectory.existsSync()
          ? photoDirectory.listSync().whereType<File>().toList()
          : <File>[];
      archive.addFile(
        ArchiveFile.string(
          _manifestName,
          jsonEncode({
            'format': formatName,
            'formatVersion': formatVersion,
            'schemaVersion': DatabaseSchema.versionOf(database.db),
            'createdAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
            'photoCount': photos.length,
          }),
        ),
      );
      archive.addFile(
        ArchiveFile.bytes(_databaseName, File(copyPath).readAsBytesSync()),
      );
      archive.addFile(ArchiveFile.string(_settingsName, jsonEncode(settings)));
      for (final photo in photos) {
        final bytes = photo.readAsBytesSync();
        // Fotos sind bereits komprimiert.
        archive.addFile(
          ArchiveFile.noCompress(
            '${PhotoFiles.directoryName}/${p.basename(photo.path)}',
            bytes.length,
            bytes,
          ),
        );
      }
      return ZipEncoder().encodeBytes(archive);
    } finally {
      temp.deleteSync(recursive: true);
    }
  }

  /// Liest und prüft eine Backup-Datei.
  BackupContents read(Uint8List bytes) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } on Object catch (error) {
      debugPrint('FoodLog: Backup nicht lesbar – $error');
      throw const BackupException('Die Datei ist kein FoodLog-Backup.');
    }
    final manifest = _json(archive.find(_manifestName));
    if (manifest == null || manifest['format'] != formatName) {
      throw const BackupException('Die Datei ist kein FoodLog-Backup.');
    }
    final version = manifest['formatVersion'];
    if (version is! int || version < 1) {
      throw const BackupException('Die Datei ist kein FoodLog-Backup.');
    }
    final schema = manifest['schemaVersion'];
    if (version > formatVersion ||
        (schema is int && schema > DatabaseSchema.currentVersion)) {
      throw const BackupException(_newerVersion);
    }
    final databaseFile = archive.find(_databaseName);
    if (databaseFile == null) {
      throw const BackupException(_damaged);
    }
    final database = databaseFile.content;
    final (schemaVersion, recipeCount) = _checkDatabase(database);

    final photos = <String, Uint8List>{};
    for (final file in archive.files) {
      if (!file.isFile) continue;
      final parts = p.posix.split(file.name);
      if (parts.length != 2 || parts.first != PhotoFiles.directoryName) {
        continue;
      }
      // Nur einfache Dateinamen übernehmen, nie Pfade außerhalb des Ordners.
      final name = parts.last;
      if (name.isEmpty || name.startsWith('.')) continue;
      photos[name] = file.content;
    }

    final createdAt = manifest['createdAt'];
    return BackupContents(
      createdAt: createdAt is String
          ? DateTime.tryParse(createdAt)?.toLocal()
          : null,
      schemaVersion: schemaVersion,
      database: database,
      photos: photos,
      settings: _json(archive.find(_settingsName)) ?? const {},
      recipeCount: recipeCount,
    );
  }

  static const String _newerVersion =
      'Das Backup stammt aus einer neueren FoodLog-Version. Bitte '
      'aktualisiere die App und versuche es erneut.';
  static const String _damaged =
      'Das Backup ist beschädigt oder unvollständig.';

  Map<String, Object?>? _json(ArchiveFile? file) {
    if (file == null) return null;
    try {
      final value = jsonDecode(utf8.decode(file.content));
      return value is Map<String, Object?> ? value : null;
    } on FormatException {
      return null;
    }
  }

  /// Prüft die gesicherte Datenbank in einer temporären Kopie: lesbar,
  /// nicht aus einer neueren Version, Tabellen vorhanden.
  (int, int) _checkDatabase(Uint8List bytes) {
    final temp = Directory.systemTemp.createTempSync('foodlog_check_');
    try {
      final path = p.join(temp.path, _databaseName);
      File(path).writeAsBytesSync(bytes, flush: true);
      final sqlite.Database database;
      try {
        database = sqlite.sqlite3.open(path, mode: sqlite.OpenMode.readOnly);
      } on sqlite.SqliteException {
        throw const BackupException(_damaged);
      }
      try {
        final version = DatabaseSchema.versionOf(database);
        if (version > DatabaseSchema.currentVersion) {
          throw const BackupException(_newerVersion);
        }
        if (version < 1) throw const BackupException(_damaged);
        final check = database.select('PRAGMA quick_check').first.columnAt(0);
        if (check != 'ok') throw const BackupException(_damaged);
        final recipes =
            database.select('SELECT COUNT(*) FROM recipes').first.columnAt(0)
                as int;
        return (version, recipes);
      } on sqlite.SqliteException {
        throw const BackupException(_damaged);
      } finally {
        database.close();
      }
    } finally {
      temp.deleteSync(recursive: true);
    }
  }

  /// Vorhandene Sicherheitskopien, neueste zuerst.
  List<SafetyCopy> safetyCopies() {
    final directory = Directory(safetyDirectoryPath);
    if (!directory.existsSync()) return [];
    final copies = <SafetyCopy>[];
    for (final file in directory.listSync().whereType<File>()) {
      final name = p.basename(file.path);
      if (!name.startsWith(_safetyPrefix) ||
          !name.endsWith('.$fileExtension')) {
        continue;
      }
      final stamp = int.tryParse(
        name.substring(
          _safetyPrefix.length,
          name.length - fileExtension.length - 1,
        ),
      );
      if (stamp == null) continue;
      copies.add(
        SafetyCopy(
          file: file,
          createdAt: DateTime.fromMicrosecondsSinceEpoch(
            stamp,
            isUtc: true,
          ).toLocal(),
        ),
      );
    }
    copies.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return copies;
  }

  /// Sichert den aktuellen Stand als Sicherheitskopie. Es bleiben die
  /// letzten [keepSafetyCopies] Kopien erhalten.
  SafetyCopy createSafetyCopy(
    AppDatabase database, {
    required Map<String, Object?> settings,
    DateTime? now,
  }) {
    final time = (now ?? DateTime.now()).toUtc();
    Directory(safetyDirectoryPath).createSync(recursive: true);
    var stamp = time.microsecondsSinceEpoch;
    // Eindeutig, auch wenn zwei Kopien im selben Moment entstehen.
    while (File(_safetyPath(stamp)).existsSync()) {
      stamp++;
    }
    final file = File(_safetyPath(stamp))
      ..writeAsBytesSync(
        create(database, settings: settings, now: time),
        flush: true,
      );
    for (final old in safetyCopies().skip(keepSafetyCopies)) {
      old.file.deleteSync();
    }
    return SafetyCopy(file: file, createdAt: time.toLocal());
  }

  String _safetyPath(int stamp) =>
      p.join(safetyDirectoryPath, '$_safetyPrefix$stamp.$fileExtension');

  /// Ersetzt alle Daten durch [contents].
  ///
  /// Vorher wird eine Sicherheitskopie angelegt. [current] wird geschlossen;
  /// zurück kommt die neu geöffnete Datenbank, auf die fällige Migrationen
  /// bereits angewendet sind. Schlägt etwas fehl, wird der vorherige Stand
  /// aus der Sicherheitskopie zurückgeholt.
  AppDatabase restore(
    BackupContents contents, {
    required AppDatabase current,
    required Map<String, Object?> settings,
    DateTime? now,
  }) {
    final safety = createSafetyCopy(current, settings: settings, now: now);
    current.close();
    try {
      _install(contents);
      return AppDatabase.openInDirectory(directoryPath);
    } on Object catch (error, stackTrace) {
      debugPrint('FoodLog: Wiederherstellen fehlgeschlagen – $error');
      debugPrintStack(stackTrace: stackTrace);
      _install(read(safety.file.readAsBytesSync()));
      // Der bisherige Stand ist wieder da; die Datenbank wird erneut
      // geöffnet, bevor der Fehler gemeldet wird.
      AppDatabase.openInDirectory(directoryPath).close();
      throw const BackupException(
        'Das Backup konnte nicht wiederhergestellt werden. Deine bisherigen '
        'Daten sind unverändert.',
      );
    }
  }

  void _install(BackupContents contents) {
    final databasePath = p.join(directoryPath, AppDatabase.fileName);
    for (final suffix in ['', '-wal', '-shm', '-journal']) {
      final file = File('$databasePath$suffix');
      if (file.existsSync()) file.deleteSync();
    }
    File(databasePath).writeAsBytesSync(contents.database, flush: true);
    final photos = Directory(p.join(directoryPath, PhotoFiles.directoryName));
    if (photos.existsSync()) photos.deleteSync(recursive: true);
    photos.createSync(recursive: true);
    for (final entry in contents.photos.entries) {
      File(p.join(photos.path, entry.key))
          .writeAsBytesSync(entry.value, flush: true);
    }
  }
}
