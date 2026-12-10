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

  /// Wartezeit bei gesperrter Datei; derselbe Wert gilt für den
  /// Siri-Kurzbefehl (`ios/Runner/ShoppingListWriter.swift`).
  static const int busyTimeoutMilliseconds = 3000;

  final sqlite.Database db;
  final PhotoFiles photos;
  late final StreamSubscription<sqlite.SqliteUpdate> _updates;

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
  static String? _directoryPath;

  /// Verzeichnis der Datenbank und Fotos (Dokumente-Ordner der App).
  static Future<String> directoryPath() async =>
      _directoryPath ??= (await getApplicationDocumentsDirectory()).path;

  /// Legt das Verzeichnis fest, statt den Dokumente-Ordner zu verwenden
  /// (für Widget-Tests). Eine bereits geöffnete Datenbank wird verworfen.
  static void useDirectory(String path) {
    _directoryPath = path;
    _shared = null;
  }

  /// Öffnet die App-Datenbank genau einmal, auch bei gleichzeitigen Aufrufen.
  /// Schlägt das Öffnen fehl, wird beim nächsten Aufruf erneut versucht.
  static Future<AppDatabase> shared() {
    return _shared ??= _openShared().catchError((
      Object error,
      StackTrace stackTrace,
    ) {
      _shared = null;
      Error.throwWithStackTrace(error, stackTrace);
    });
  }

  static Future<AppDatabase> _openShared() async {
    return openInDirectory(await directoryPath());
  }

  /// Ersetzt die gemeinsame Datenbank, z. B. nach dem Wiederherstellen
  /// eines Backups. Die bisherige Verbindung muss bereits geschlossen sein.
  static void adoptShared(AppDatabase database) {
    _shared = Future.value(database);
    notifyChanged();
  }

  /// Öffnet oder erstellt `foodlog.db` in [directoryPath], führt fällige
  /// Migrationen aus und übernimmt beim ersten Start die Altdaten.
  static AppDatabase openInDirectory(String directoryPath) {
    final legacyFiles = legacyFileNames
        .map((name) => p.join(directoryPath, name))
        .where((path) => File(path).existsSync())
        .toList();
    final database = sqlite.sqlite3.open(p.join(directoryPath, fileName));
    try {
      // Der Siri-Kurzbefehl schreibt über eine eigene Verbindung. Ist die
      // Datei gerade gesperrt, wird kurz gewartet statt sofort abzubrechen.
      database.execute('PRAGMA busy_timeout = $busyTimeoutMilliseconds');
      DatabaseSchema.migrate(database, legacyDatabases: legacyFiles);
    } catch (_) {
      database.close();
      rethrow;
    }
    // Erst nach erfolgreicher Übernahme umbenennen. Die Altdateien bleiben
    // als Sicherung erhalten, werden aber nie erneut eingelesen.
    for (final path in legacyFiles) {
      File(path).renameSync('$path$legacyBackupSuffix');
    }
    return AppDatabase._(database, PhotoFiles(directoryPath));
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
    _updates.cancel();
    db.close();
  }
}
