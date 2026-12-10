import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;

import 'photo_files.dart';

/// Schema der gemeinsamen Datenbank `foodlog.db` mit Versionierung über
/// `PRAGMA user_version`.
///
/// Jede Migration läuft in einer eigenen Transaktion. Schlägt sie fehl,
/// bleiben Daten und Versionsnummer unverändert.
abstract final class DatabaseSchema {
  /// Aktuelle Schemaversion – entspricht der Anzahl der Migrationen.
  static int get currentVersion => _migrations.length;

  /// Migrationen in fester Reihenfolge. Index 0 führt von Version 0 auf 1.
  /// Bestehende Einträge niemals ändern, nur neue anhängen.
  static final List<void Function(sqlite.Database, _MigrationContext)>
  _migrations = [_createInitialTables, _makePhotoPathsRelative];

  static int versionOf(sqlite.Database database) =>
      database.select('PRAGMA user_version').first.columnAt(0) as int;

  /// Bringt [database] auf [currentVersion].
  ///
  /// [legacyDatabases] sind die Dateien der Versionen bis 0.9
  /// (`foodlog_recipes.db`, `foodlog_pantry.db`). Ihre Daten werden beim
  /// Anlegen des Schemas (Version 0 → 1) übernommen.
  static void migrate(
    sqlite.Database database, {
    List<String> legacyDatabases = const [],
  }) {
    final version = versionOf(database);
    if (version > currentVersion) {
      throw StateError(
        'Die Datenbank stammt aus einer neueren App-Version '
        '(Schema $version). Bitte FoodLog aktualisieren.',
      );
    }
    final context = _MigrationContext(legacyDatabases);
    for (var next = version; next < currentVersion; next++) {
      context.attachIfNeeded(database, next);
      try {
        database.execute('BEGIN IMMEDIATE');
        try {
          _migrations[next](database, context);
          database.execute('PRAGMA user_version = ${next + 1}');
          database.execute('COMMIT');
        } catch (_) {
          database.execute('ROLLBACK');
          rethrow;
        }
      } finally {
        context.detachAll(database);
      }
    }
  }

  // Version 1: alle Tabellen in einer Datei, Daten aus 0.x übernehmen.
  static void _createInitialTables(
    sqlite.Database database,
    _MigrationContext context,
  ) {
    database.execute('''
      CREATE TABLE IF NOT EXISTS recipe_folders (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        parent_id TEXT
      )
    ''');
    database.execute('''
      CREATE TABLE IF NOT EXISTS recipes (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        ingredients TEXT NOT NULL,
        steps TEXT NOT NULL,
        minutes INTEGER NOT NULL,
        servings INTEGER NOT NULL,
        folder_ids TEXT NOT NULL,
        favorite INTEGER NOT NULL DEFAULT 0
      )
    ''');
    database.execute('''
      CREATE TABLE IF NOT EXISTS recipe_photos (
        id TEXT PRIMARY KEY,
        recipe_id TEXT NOT NULL,
        file_path TEXT NOT NULL,
        step_index INTEGER,
        position INTEGER NOT NULL DEFAULT 0
      )
    ''');
    database.execute(
      'CREATE INDEX IF NOT EXISTS recipe_photos_recipe '
      'ON recipe_photos (recipe_id, position)',
    );
    database.execute('''
      CREATE TABLE IF NOT EXISTS pantry_items (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        quantity REAL NOT NULL,
        unit TEXT NOT NULL,
        category TEXT NOT NULL,
        location TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        best_before TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    database.execute('''
      CREATE TABLE IF NOT EXISTS shopping_items (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        quantity REAL NOT NULL,
        unit TEXT NOT NULL,
        completed INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    for (final alias in context.attachedAliases) {
      for (final table in _legacyTables.entries) {
        final exists = database.select(
          'SELECT 1 FROM "$alias".sqlite_master '
          "WHERE type = 'table' AND name = ?",
          [table.key],
        );
        if (exists.isEmpty) continue;
        final columns = table.value.join(', ');
        database.execute(
          'INSERT OR IGNORE INTO main.${table.key} ($columns) '
          'SELECT $columns FROM "$alias".${table.key}',
        );
      }
    }
  }

  // Spalten der Tabellen aus den Versionen bis 0.9.
  static const Map<String, List<String>> _legacyTables = {
    'recipe_folders': ['id', 'name', 'parent_id'],
    'recipes': [
      'id',
      'title',
      'description',
      'ingredients',
      'steps',
      'minutes',
      'servings',
      'folder_ids',
      'favorite',
    ],
    'recipe_photos': ['id', 'recipe_id', 'file_path', 'step_index', 'position'],
    'pantry_items': [
      'id',
      'name',
      'quantity',
      'unit',
      'category',
      'location',
      'note',
      'best_before',
      'created_at',
      'updated_at',
    ],
    'shopping_items': [
      'id',
      'name',
      'quantity',
      'unit',
      'completed',
      'created_at',
      'updated_at',
    ],
  };

  // Version 2: Fotopfade relativ zum Dokumente-Verzeichnis speichern.
  // Bis 0.9 wurden absolute Pfade gespeichert, die nach einem App-Update
  // unter iOS ins Leere zeigen, weil sich der Container-Pfad ändert.
  static void _makePhotoPathsRelative(
    sqlite.Database database,
    _MigrationContext context,
  ) {
    final rows = database.select('SELECT id, file_path FROM recipe_photos');
    for (final row in rows) {
      final stored = row['file_path'] as String;
      final relative = PhotoFiles.relativePathFor(stored);
      if (relative == stored) continue;
      database.execute('UPDATE recipe_photos SET file_path = ? WHERE id = ?', [
        relative,
        row['id'],
      ]);
    }
  }
}

/// Hilfsdaten für Migrationen, z. B. angehängte Altdatenbanken.
class _MigrationContext {
  _MigrationContext(this.legacyDatabases);

  final List<String> legacyDatabases;
  final List<String> attachedAliases = [];

  // ATTACH und DETACH sind innerhalb einer Transaktion nicht zuverlässig
  // möglich, deshalb werden Altdatenbanken vor der Migration angehängt.
  void attachIfNeeded(sqlite.Database database, int fromVersion) {
    if (fromVersion != 0) return;
    for (var i = 0; i < legacyDatabases.length; i++) {
      final alias = 'legacy_$i';
      database.execute('ATTACH DATABASE ? AS "$alias"', [
        p.normalize(legacyDatabases[i]),
      ]);
      attachedAliases.add(alias);
    }
  }

  void detachAll(sqlite.Database database) {
    for (final alias in attachedAliases) {
      database.execute('DETACH DATABASE "$alias"');
    }
    attachedAliases.clear();
  }
}
