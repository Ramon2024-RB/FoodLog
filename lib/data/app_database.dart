import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import 'photo_files.dart';
import 'schema.dart';

/// Liefert die geöffnete Datenbank; in Tests durch eine eigene ersetzbar.
typedef DatabaseOpener = Future<AppDatabase> Function();

/// Gemeinsame SQLite-Datenbank der App (`foodlog.db`).
///
/// Rezepte, Vorrat und Einkaufsliste liegen in einer Datei und teilen sich
/// eine Verbindung. Die Datenbank bleibt für die Laufzeit der App geöffnet.
class AppDatabase {
  AppDatabase._(this.db, this.photos) {
    // Jede Änderung an einer Tabelle wird gebündelt gemeldet, damit alle
    // Bereiche der App ihre Anzeige aktualisieren können.
    _updates = db.updates.listen((_) => _scheduleChangeNotification());
  }

  static const String fileName = 'foodlog.db';

  /// Dateien der Versionen bis 0.9, deren Daten einmalig übernommen werden.
  static const List<String> legacyFileNames = [
    'foodlog_recipes.db',
    'foodlog_pantry.db',
  ];

  /// Endung, mit der übernommene Altdateien als Sicherung liegen bleiben.
  static const String legacyBackupSuffix = '.backup';

  /// Endung für Altdateien, die sich nicht öffnen lassen. Sie werden bei
  /// der Übernahme übersprungen, aber nicht gelöscht.
  static const String legacyDamagedSuffix = '.defekt';

  /// Begleitdateien einer SQLite-Datenbank (Write-Ahead-Log, Journal).
  static const List<String> companionSuffixes = ['-wal', '-shm', '-journal'];

  /// Wartezeit bei gesperrter Datei; derselbe Wert gilt für den
  /// Siri-Kurzbefehl (`ios/Runner/ShoppingListWriter.swift`).
  static const int busyTimeoutMilliseconds = 3000;

  final sqlite.Database db;
  final PhotoFiles photos;
  late final StreamSubscription<sqlite.SqliteUpdate> _updates;
  bool _isOpen = true;

  /// `false`, sobald die Verbindung geschlossen wurde, z. B. beim
  /// Wiederherstellen eines Backups.
  bool get isOpen => _isOpen;

  /// Zählt Änderungen an den Daten. Seiten hören darauf und laden neu.
  static final ValueNotifier<int> changes = ValueNotifier(0);
  static bool _changeScheduled = false;

  static void _scheduleChangeNotification() {
    if (_changeScheduled) return;
    _changeScheduled = true;
    scheduleMicrotask(() {
      _changeScheduled = false;
      changes.value++;
    });
  }

  /// Meldet allen Seiten, dass sich die Daten geändert haben, z. B. nach
  /// dem Wiederherstellen eines Backups.
  static void notifyChanged() => _scheduleChangeNotification();

  static Future<AppDatabase>? _shared;
  static AppDatabase? _sharedDatabase;
  static String? _directoryPath;

  /// Verzeichnis der Datenbank und Fotos (Dokumente-Ordner der App).
  static Future<String> directoryPath() async =>
      _directoryPath ??= (await getApplicationDocumentsDirectory()).path;

  /// Legt das Verzeichnis fest, statt den Dokumente-Ordner zu verwenden
  /// (für Widget-Tests). Eine bereits geöffnete Datenbank wird verworfen.
  static void useDirectory(String path) {
    _directoryPath = path;
    _shared = null;
    _sharedDatabase = null;
  }

  /// Öffnet die App-Datenbank genau einmal, auch bei gleichzeitigen Aufrufen.
  /// Schlägt das Öffnen fehl oder wurde die Verbindung inzwischen
  /// geschlossen, wird beim nächsten Aufruf neu geöffnet.
  static Future<AppDatabase> shared() {
    final current = _sharedDatabase;
    if (current != null && !current.isOpen) {
      _shared = null;
      _sharedDatabase = null;
    }
    return _shared ??= _openShared().catchError((
      Object error,
      StackTrace stackTrace,
    ) {
      _shared = null;
      Error.throwWithStackTrace(error, stackTrace);
    });
  }

  static Future<AppDatabase> _openShared() async {
    final database = openInDirectory(await directoryPath());
    _sharedDatabase = database;
    return database;
  }

  /// Ersetzt die gemeinsame Datenbank, z. B. nach dem Wiederherstellen
  /// eines Backups. Die bisherige Verbindung muss bereits geschlossen sein.
  static void adoptShared(AppDatabase database) {
    _shared = Future.value(database);
    _sharedDatabase = database;
    notifyChanged();
  }

  /// Verwirft die gemeinsame Datenbank, damit der nächste Zugriff sie neu
  /// öffnet, z. B. nach einem fehlgeschlagenen Wiederherstellen.
  static void forgetShared() {
    _shared = null;
    _sharedDatabase = null;
    notifyChanged();
  }

  /// Öffnet oder erstellt `foodlog.db` in [directoryPath], führt fällige
  /// Migrationen aus und übernimmt beim ersten Start die Altdaten.
  ///
  /// Lässt sich die Datei nicht öffnen oder schlägt eine Migration fehl,
  /// kommt eine [SchemaMigrationException]; stammt sie aus einer neueren
  /// Version, eine [SchemaTooNewException].
  static AppDatabase openInDirectory(String directoryPath) {
    final legacyFiles = <String>[];
    for (final name in legacyFileNames) {
      final path = p.join(directoryPath, name);
      if (!File(path).existsSync()) continue;
      if (_isReadable(path)) {
        legacyFiles.add(path);
      } else {
        // Eine unlesbare Altdatei darf den Start nicht dauerhaft blockieren.
        debugPrint('FoodLog: Altdatei $name nicht lesbar, wird übersprungen');
        _renameWithCompanions(path, '$path$legacyDamagedSuffix');
      }
    }
    final sqlite.Database database;
    try {
      database = sqlite.sqlite3.open(p.join(directoryPath, fileName));
    } on sqlite.SqliteException catch (error) {
      throw SchemaMigrationException(-1, error);
    }
    try {
      // Der Siri-Kurzbefehl schreibt über eine eigene Verbindung. Ist die
      // Datei gerade gesperrt, wird kurz gewartet statt sofort abzubrechen.
      database.execute('PRAGMA busy_timeout = $busyTimeoutMilliseconds');
      // Keine Funktionen aus dem Schema (z. B. in Triggern) ausführen.
      database.execute('PRAGMA trusted_schema = OFF');
      DatabaseSchema.migrate(database, legacyDatabases: legacyFiles);
    } on SchemaTooNewException {
      database.close();
      rethrow;
    } on SchemaMigrationException {
      database.close();
      rethrow;
    } on Object catch (error) {
      database.close();
      throw SchemaMigrationException(-1, error);
    }
    // Erst nach erfolgreicher Übernahme umbenennen. Die Altdateien bleiben
    // als Sicherung erhalten, werden aber nie erneut eingelesen.
    for (final path in legacyFiles) {
      _renameWithCompanions(path, '$path$legacyBackupSuffix');
    }
    return AppDatabase._(database, PhotoFiles(directoryPath));
  }

  // Prüft, ob sich eine Altdatei lesen lässt.
  static bool _isReadable(String path) {
    try {
      final database = sqlite.sqlite3.open(
        path,
        mode: sqlite.OpenMode.readOnly,
      );
      try {
        database.select('SELECT name FROM sqlite_master');
        return true;
      } finally {
        database.close();
      }
    } on sqlite.SqliteException {
      return false;
    }
  }

  // Benennt eine Datenbankdatei samt verwaister Begleitdateien um, damit
  // ein altes Write-Ahead-Log nicht an einer neuen Datei gleichen Namens
  // hängen bleibt.
  static void _renameWithCompanions(String path, String target) {
    File(path).renameSync(target);
    for (final suffix in companionSuffixes) {
      final companion = File('$path$suffix');
      if (companion.existsSync()) companion.renameSync('$target$suffix');
    }
  }

  /// Führt [action] in einer Transaktion aus; bei Fehlern wird alles
  /// zurückgerollt.
  T transaction<T>(T Function() action) {
    db.execute('BEGIN IMMEDIATE');
    try {
      final result = action();
      db.execute('COMMIT');
      return result;
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  /// Schreibt eine in sich stimmige Kopie der Datenbank nach [path].
  void copyTo(String path) {
    db.execute('VACUUM INTO ?', [path]);
  }

  void close() {
    if (!_isOpen) return;
    _isOpen = false;
    _updates.cancel();
    db.close();
  }
}
