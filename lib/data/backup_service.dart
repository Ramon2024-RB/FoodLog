import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;

import 'app_database.dart';
import 'meal_plan_storage.dart';
import 'pantry_storage.dart';
import 'photo_files.dart';
import 'recipe_storage.dart';
import 'schema.dart';
import 'shopping_storage.dart';

/// Fehler beim Sichern oder Wiederherstellen mit einer verständlichen
/// Meldung für die Anzeige.
class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Gelesener und geprüfter Inhalt einer Backup-Datei.
///
/// Datenbank und Fotos liegen entpackt in [stagingPath] und werden beim
/// Wiederherstellen per Umbenennen übernommen. Wird nicht wiederhergestellt,
/// muss [discard] das Verzeichnis entfernen.
class BackupContents {
  const BackupContents({
    required this.createdAt,
    required this.schemaVersion,
    required this.stagingPath,
    required this.photoNames,
    required this.settings,
    required this.recipeCount,
  });

  final DateTime? createdAt;

  /// Schemaversion der gesicherten Datenbank.
  final int schemaVersion;

  /// Verzeichnis mit `foodlog.db` und `recipe_photos/`.
  final String stagingPath;

  /// Dateinamen der enthaltenen Fotos.
  final List<String> photoNames;
  final Map<String, Object?> settings;
  final int recipeCount;

  /// Entfernt die entpackten Dateien.
  void discard() {
    final directory = Directory(stagingPath);
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  }
}

/// Automatische Sicherheitskopie vor dem Wiederherstellen.
class SafetyCopy {
  const SafetyCopy({required this.file, required this.createdAt});

  final File file;

  /// Zeitpunkt in lokaler Zeit.
  final DateTime createdAt;
}

/// Obergrenzen beim Entpacken, damit eine manipulierte Datei (z. B. eine
/// ZIP-Bombe) weder Speicher noch Gerät füllt.
class BackupLimits {
  const BackupLimits({
    this.databaseBytes = 1024 * 1024 * 1024,
    this.photoBytes = 64 * 1024 * 1024,
    this.metadataBytes = 1024 * 1024,
    this.totalBytes = 8 * 1024 * 1024 * 1024,
    this.entries = 20000,
  });

  /// Größe der Datenbank.
  final int databaseBytes;

  /// Größe eines einzelnen Fotos.
  final int photoBytes;

  /// Größe von `manifest.json` und `settings.json`.
  final int metadataBytes;

  /// Summe aller entpackten Einträge.
  final int totalBytes;

  /// Anzahl der Einträge im Archiv.
  final int entries;
}

/// Backups als `.foodlog`-Datei: ein ZIP-Archiv mit Datenbank, Fotos und
/// Einstellungen.
///
/// Aufbau: `manifest.json` (Format, Version, Schema, Datum),
/// `foodlog.db` (Kopie per `VACUUM INTO`), `recipe_photos/…` und
/// `settings.json`. Backups sind nicht verschlüsselt. Erstellen und
/// Entpacken laufen über Dateien, nie komplett im Speicher.
class BackupService {
  BackupService({
    required this.directoryPath,
    required this.safetyDirectoryPath,
    this.keepSafetyCopies = 3,
    this.limits = const BackupLimits(),
  });

  static const String formatName = 'foodlog-backup';
  static const int formatVersion = 1;
  static const String fileExtension = 'foodlog';
  static const String mimeType = 'application/zip';

  static const String _manifestName = 'manifest.json';
  static const String _databaseName = 'foodlog.db';
  static const String _settingsName = 'settings.json';
  static const String _safetyPrefix = 'sicherheitskopie-';
  static const String _rawSafetyPrefix = 'rohkopie-';

  /// Arbeitsordner für entpackte Backups und den beiseitegelegten Stand.
  /// Er liegt neben der Datenbank, damit Umbenennen ohne Kopieren geht.
  static const String _workDirectoryName = '.restore';

  /// Verzeichnis mit Datenbank und Fotos (Dokumente-Ordner der App).
  final String directoryPath;

  /// Ablage der automatischen Sicherheitskopien.
  final String safetyDirectoryPath;
  final int keepSafetyCopies;
  final BackupLimits limits;

  String get _workPath => p.join(directoryPath, _workDirectoryName);

  /// Vorgeschlagener Dateiname, z. B. „FoodLog-Backup-2026-12-10.foodlog“.
  static String suggestedFileName(DateTime date) =>
      'FoodLog-Backup-${_date(date)}.$fileExtension';

  static String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// Entfernt entpackte Backups, die nach einem Abbruch liegen geblieben
  /// sind. Beiseitegelegte Stände bleiben erhalten.
  void discardStaleStaging() {
    final directory = Directory(_workPath);
    if (!directory.existsSync()) return;
    for (final entry in directory.listSync().whereType<Directory>()) {
      if (p.basename(entry.path).startsWith('staging-')) {
        entry.deleteSync(recursive: true);
      }
    }
  }

  /// Schreibt ein Backup des aktuellen Stands nach [targetPath].
  void createFile(
    AppDatabase database,
    String targetPath, {
    required Map<String, Object?> settings,
    DateTime? now,
  }) {
    final temp = Directory.systemTemp.createTempSync('foodlog_backup_');
    try {
      final copyPath = p.join(temp.path, _databaseName);
      database.copyTo(copyPath);
      final photoDirectory = Directory(
        p.join(directoryPath, PhotoFiles.directoryName),
      );
      final photos = photoDirectory.existsSync()
          ? photoDirectory.listSync().whereType<File>().toList()
          : <File>[];
      final encoder = ZipFileEncoder()..create(targetPath);
      try {
        encoder.addArchiveFile(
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
        encoder.addFileSync(File(copyPath), _databaseName);
        encoder.addArchiveFile(
          ArchiveFile.string(_settingsName, jsonEncode(settings)),
        );
        for (final photo in photos) {
          // Fotos sind bereits komprimiert und werden gestreamt übernommen.
          encoder.addFileSync(
            photo,
            '${PhotoFiles.directoryName}/${p.basename(photo.path)}',
            ZipFileEncoder.store,
          );
        }
      } finally {
        encoder.closeSync();
      }
    } finally {
      temp.deleteSync(recursive: true);
    }
  }

  /// Liest und prüft die Backup-Datei unter [path] und entpackt sie in
  /// einen Arbeitsordner.
  BackupContents read(String path) {
    final InputFileStream input;
    try {
      input = InputFileStream(path);
    } on Object catch (error) {
      debugPrint('FoodLog: Backup nicht lesbar – $error');
      throw const BackupException(_notABackup);
    }
    final staging = Directory(_workPath)..createSync(recursive: true);
    final target = staging.createTempSync('staging-');
    try {
      final Archive archive;
      try {
        archive = ZipDecoder().decodeStream(input, throwOnError: true);
      } on Object catch (error) {
        debugPrint('FoodLog: Backup nicht lesbar – $error');
        throw const BackupException(_notABackup);
      }
      if (archive.files.length > limits.entries) {
        throw const BackupException(_tooLarge);
      }
      final budget = _Budget(limits.totalBytes);
      final manifest = _json(archive.find(_manifestName), budget);
      if (manifest == null || manifest['format'] != formatName) {
        throw const BackupException(_notABackup);
      }
      final version = manifest['formatVersion'];
      if (version is! int || version < 1) {
        throw const BackupException(_notABackup);
      }
      final schema = manifest['schemaVersion'];
      if (version > formatVersion ||
          (schema is int && schema > DatabaseSchema.currentVersion)) {
        throw const BackupException(_newerVersion);
      }
      final databaseFile = archive.find(_databaseName);
      if (databaseFile == null || !databaseFile.isFile) {
        throw const BackupException(_damaged);
      }
      final databasePath = p.join(target.path, _databaseName);
      _extract(databaseFile, databasePath, limits.databaseBytes, budget);
      final (schemaVersion, recipeCount) = checkDatabase(databasePath);

      final photoDirectory = Directory(
        p.join(target.path, PhotoFiles.directoryName),
      )..createSync();
      final photoNames = <String>[];
      for (final file in archive.files) {
        if (!file.isFile) continue;
        final parts = p.posix.split(file.name);
        if (parts.length != 2 || parts.first != PhotoFiles.directoryName) {
          continue;
        }
        // Nur einfache Dateinamen übernehmen, nie Pfade außerhalb des Ordners.
        final name = parts.last;
        if (name.isEmpty || name.startsWith('.') || name.contains(r'\')) {
          continue;
        }
        _extract(
          file,
          p.join(photoDirectory.path, name),
          limits.photoBytes,
          budget,
        );
        photoNames.add(name);
      }

      final createdAt = manifest['createdAt'];
      return BackupContents(
        createdAt: createdAt is String
            ? DateTime.tryParse(createdAt)?.toLocal()
            : null,
        schemaVersion: schemaVersion,
        stagingPath: target.path,
        photoNames: photoNames,
        settings: _json(archive.find(_settingsName), budget) ?? const {},
        recipeCount: recipeCount,
      );
    } on Object {
      target.deleteSync(recursive: true);
      rethrow;
    } finally {
      input.closeSync();
    }
  }

  static const String _notABackup = 'Die Datei ist kein FoodLog-Backup.';
  static const String _newerVersion =
      'Das Backup stammt aus einer neueren FoodLog-Version. Bitte '
      'aktualisiere die App und versuche es erneut.';
  static const String _damaged =
      'Das Backup ist beschädigt oder unvollständig.';
  static const String _tooLarge =
      'Das Backup ist ungewöhnlich groß und wurde aus Sicherheitsgründen '
      'nicht geöffnet.';

  // Entpackt [file] nach [path] und bricht ab, sobald mehr als [maxBytes]
  // oder insgesamt mehr als das Budget geschrieben würden. Die Angaben im
  // ZIP-Verzeichnis werden vorab geprüft, aber nicht blind geglaubt.
  void _extract(ArchiveFile file, String path, int maxBytes, _Budget budget) {
    if (file.size > maxBytes || file.size > budget.remaining) {
      throw const BackupException(_tooLarge);
    }
    final output = OutputFileStream(path);
    final limited = _LimitedOutputStream(output, maxBytes, budget);
    try {
      file.writeContent(limited);
    } on BackupException {
      rethrow;
    } on Object catch (error) {
      if (limited.exceeded) throw const BackupException(_tooLarge);
      debugPrint('FoodLog: Backup-Eintrag ${file.name} nicht lesbar – $error');
      throw const BackupException(_damaged);
    } finally {
      output.closeSync();
    }
    if (limited.exceeded) throw const BackupException(_tooLarge);
  }

  Map<String, Object?>? _json(ArchiveFile? file, _Budget budget) {
    if (file == null || !file.isFile) return null;
    if (file.size > limits.metadataBytes) {
      throw const BackupException(_tooLarge);
    }
    final output = OutputMemoryStream();
    final limited = _LimitedOutputStream(output, limits.metadataBytes, budget);
    try {
      file.writeContent(limited);
      final value = jsonDecode(utf8.decode(output.getBytes()));
      return value is Map<String, Object?> ? value : null;
    } on BackupException {
      rethrow;
    } on Object catch (error) {
      if (limited.exceeded) throw const BackupException(_tooLarge);
      debugPrint('FoodLog: ${file.name} nicht lesbar – $error');
      return null;
    }
  }

  /// Prüft eine gesicherte Datenbank: lesbar, nicht aus einer neueren
  /// Version, genau die Tabellen und Spalten ihrer Schemaversion, keine
  /// Trigger oder Views. Liefert Schemaversion und Anzahl der Rezepte.
  static (int, int) checkDatabase(String path) {
    final sqlite.Database database;
    try {
      database = sqlite.sqlite3.open(path, mode: sqlite.OpenMode.readOnly);
    } on sqlite.SqliteException {
      throw const BackupException(_damaged);
    }
    try {
      // Nichts aus dem fremden Schema ausführen.
      database.execute('PRAGMA trusted_schema = OFF');
      final version = DatabaseSchema.versionOf(database);
      if (version > DatabaseSchema.currentVersion) {
        throw const BackupException(_newerVersion);
      }
      if (version < 1) throw const BackupException(_damaged);
      final check = database.select('PRAGMA quick_check').first.columnAt(0);
      if (check != 'ok') throw const BackupException(_damaged);
      final active = database.select(
        "SELECT 1 FROM sqlite_master WHERE type IN ('trigger', 'view')",
      );
      if (active.isNotEmpty) throw const BackupException(_damaged);
      final expected = DatabaseSchema.expectedTables(version);
      final actual = DatabaseSchema.tablesOf(database);
      final matches =
          setEquals(expected.keys.toSet(), actual.keys.toSet()) &&
          expected.entries.every(
            (table) => setEquals(table.value, actual[table.key]),
          );
      if (!matches) throw const BackupException(_damaged);
      final recipes =
          database.select('SELECT COUNT(*) FROM recipes').first.columnAt(0)
              as int;
      return (version, recipes);
    } on sqlite.SqliteException {
      throw const BackupException(_damaged);
    } finally {
      database.close();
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

  /// Rohkopien (Ordner mit `foodlog.db` und Fotos), neueste zuerst. Sie
  /// entstehen, wenn sich die Datenbank nicht öffnen ließ.
  List<Directory> rawSafetyCopies() {
    final directory = Directory(safetyDirectoryPath);
    if (!directory.existsSync()) return [];
    final copies = [
      for (final entry in directory.listSync().whereType<Directory>())
        if (p.basename(entry.path).startsWith(_rawSafetyPrefix)) entry,
    ];
    copies.sort((a, b) => p.basename(b.path).compareTo(p.basename(a.path)));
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
    final path = _uniquePath(
      time,
      (stamp) =>
          p.join(safetyDirectoryPath, '$_safetyPrefix$stamp.$fileExtension'),
    );
    final partial = '$path.partial';
    try {
      createFile(database, partial, settings: settings, now: time);
      File(partial).renameSync(path);
    } on Object {
      final file = File(partial);
      if (file.existsSync()) file.deleteSync();
      rethrow;
    }
    for (final old in safetyCopies().skip(keepSafetyCopies)) {
      old.file.deleteSync();
    }
    return SafetyCopy(file: File(path), createdAt: time.toLocal());
  }

  /// Kopiert `foodlog.db` (mit Begleitdateien) und die Fotos unverändert in
  /// die Ablage der Sicherheitskopien. Für den Fall, dass sich die
  /// Datenbank nicht öffnen lässt und deshalb keine normale
  /// Sicherheitskopie möglich ist.
  Directory createRawSafetyCopy({DateTime? now}) {
    final time = (now ?? DateTime.now()).toUtc();
    Directory(safetyDirectoryPath).createSync(recursive: true);
    final target = Directory(
      _uniquePath(
        time,
        (stamp) => p.join(safetyDirectoryPath, '$_rawSafetyPrefix$stamp'),
      ),
    )..createSync();
    final databasePath = p.join(directoryPath, AppDatabase.fileName);
    for (final suffix in ['', ...AppDatabase.companionSuffixes]) {
      final file = File('$databasePath$suffix');
      if (file.existsSync()) {
        file.copySync(p.join(target.path, '${AppDatabase.fileName}$suffix'));
      }
    }
    final photos = Directory(p.join(directoryPath, PhotoFiles.directoryName));
    if (photos.existsSync()) {
      final photoTarget = Directory(
        p.join(target.path, PhotoFiles.directoryName),
      )..createSync();
      for (final photo in photos.listSync().whereType<File>()) {
        photo.copySync(p.join(photoTarget.path, p.basename(photo.path)));
      }
    }
    for (final old in rawSafetyCopies().skip(keepSafetyCopies)) {
      old.deleteSync(recursive: true);
    }
    return target;
  }

  // Eindeutiger Pfad, auch wenn zwei Kopien im selben Moment entstehen.
  static String _uniquePath(DateTime time, String Function(int) pathFor) {
    var stamp = time.microsecondsSinceEpoch;
    while (FileSystemEntity.typeSync(pathFor(stamp)) !=
        FileSystemEntityType.notFound) {
      stamp++;
    }
    return pathFor(stamp);
  }

  /// Ersetzt alle Daten durch [contents].
  ///
  /// Vorher wird eine Sicherheitskopie angelegt; lässt sich [current] nicht
  /// nutzen (z. B. weil die Datenbank nicht geöffnet werden konnte), eine
  /// Rohkopie der Dateien. [current] wird geschlossen. Der bisherige Stand
  /// wird beiseitegelegt und die entpackten Dateien per Umbenennen
  /// übernommen. Zurück kommt die neu geöffnete, migrierte und probeweise
  /// gelesene Datenbank. Schlägt etwas fehl, liegt der bisherige Stand
  /// unverändert wieder an seinem Platz.
  Future<AppDatabase> restore(
    BackupContents contents, {
    required AppDatabase? current,
    required Map<String, Object?> settings,
    DateTime? now,
  }) async {
    try {
      if (current != null && current.isOpen) {
        createSafetyCopy(current, settings: settings, now: now);
        current.close();
      } else {
        createRawSafetyCopy(now: now);
      }
    } on Object catch (error, stackTrace) {
      debugPrint('FoodLog: Sicherheitskopie fehlgeschlagen – $error');
      debugPrintStack(stackTrace: stackTrace);
      contents.discard();
      throw const BackupException(
        'Vor dem Wiederherstellen konnte keine Sicherheitskopie angelegt '
        'werden. Deine bisherigen Daten sind unverändert.',
      );
    }

    final previous = (Directory(
      _workPath,
    )..createSync(recursive: true)).createTempSync('previous-');
    _moveData(from: directoryPath, to: previous.path);
    AppDatabase? restored;
    try {
      _moveData(from: contents.stagingPath, to: directoryPath);
      restored = AppDatabase.openInDirectory(directoryPath);
      await probe(restored);
    } on Object catch (error, stackTrace) {
      debugPrint('FoodLog: Wiederherstellen fehlgeschlagen – $error');
      debugPrintStack(stackTrace: stackTrace);
      restored?.close();
      _deleteData(directoryPath);
      _moveData(from: previous.path, to: directoryPath);
      previous.deleteSync(recursive: true);
      contents.discard();
      throw const BackupException(
        'Das Backup konnte nicht wiederhergestellt werden. Deine bisherigen '
        'Daten sind unverändert.',
      );
    }
    previous.deleteSync(recursive: true);
    contents.discard();
    return restored;
  }

  /// Liest alle Daten einmal über die Speicherklassen der App. Schlägt das
  /// fehl, wäre die App mit diesen Daten nicht nutzbar.
  static Future<void> probe(AppDatabase database) async {
    Future<AppDatabase> opener() async => database;
    final recipes = RecipeStorage(opener: opener);
    final pantry = PantryStorage(opener: opener);
    final shopping = ShoppingStorage(opener: opener);
    final plan = MealPlanStorage(opener: opener);
    await recipes.initialize();
    await pantry.initialize();
    await shopping.initialize();
    await plan.initialize();
    recipes.getFolders();
    for (final recipe in recipes.getRecipes()) {
      recipes.getPhotos(recipe.id);
    }
    pantry.getItems();
    shopping.getItems();
    plan.getEntries(DateTime(1), DateTime(9999, 12, 31));
  }

  // Verschiebt Datenbank (mit Begleitdateien) und Fotoordner per
  // Umbenennen von einem Verzeichnis ins andere.
  static void _moveData({required String from, required String to}) {
    for (final suffix in ['', ...AppDatabase.companionSuffixes]) {
      final file = File(p.join(from, '${AppDatabase.fileName}$suffix'));
      if (file.existsSync()) {
        file.renameSync(p.join(to, '${AppDatabase.fileName}$suffix'));
      }
    }
    final photos = Directory(p.join(from, PhotoFiles.directoryName));
    if (photos.existsSync()) {
      photos.renameSync(p.join(to, PhotoFiles.directoryName));
    }
  }

  static void _deleteData(String directory) {
    for (final suffix in ['', ...AppDatabase.companionSuffixes]) {
      final file = File(p.join(directory, '${AppDatabase.fileName}$suffix'));
      if (file.existsSync()) file.deleteSync();
    }
    final photos = Directory(p.join(directory, PhotoFiles.directoryName));
    if (photos.existsSync()) photos.deleteSync(recursive: true);
  }
}

/// Gemeinsame Obergrenze für alle Einträge eines Archivs.
class _Budget {
  _Budget(this.remaining);

  int remaining;
}

/// Gibt Schreibvorgänge weiter, bis [maxLength] Bytes oder das gemeinsame
/// Budget überschritten würden, und bricht dann ab.
class _LimitedOutputStream extends OutputStream {
  _LimitedOutputStream(this.output, this.maxLength, this.budget)
    : super(byteOrder: output.byteOrder);

  final OutputStream output;
  final int maxLength;
  final _Budget budget;
  int _written = 0;
  bool exceeded = false;

  void _add(int count) {
    _written += count;
    budget.remaining -= count;
    if (_written > maxLength || budget.remaining < 0) {
      exceeded = true;
      throw const BackupException(BackupService._tooLarge);
    }
  }

  @override
  int get length => output.length;

  @override
  void clear() => output.clear();

  @override
  void flush() => output.flush();

  @override
  void writeByte(int value) {
    _add(1);
    output.writeByte(value);
  }

  @override
  void writeBytes(List<int> bytes, {int? length}) {
    _add(length ?? bytes.length);
    output.writeBytes(bytes, length: length);
  }

  @override
  void writeStream(InputStream stream) {
    _add(stream.length);
    output.writeStream(stream);
  }

  @override
  void writeBackReference(int distance, int count) {
    _add(count);
    output.writeBackReference(distance, count);
  }

  @override
  Uint8List subset(int start, [int? end]) => output.subset(start, end);
}
