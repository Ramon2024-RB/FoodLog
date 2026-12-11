import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;

import '../domain/departments.dart';
import '../domain/ingredient_names.dart';
import '../domain/quantity.dart';
import 'photo_files.dart';

/// Die Datenbank stammt aus einer neueren App-Version und wird nicht
/// verändert.
class SchemaTooNewException implements Exception {
  const SchemaTooNewException(this.version);

  final int version;

  @override
  String toString() =>
      'Die Datenbank stammt aus einer neueren App-Version (Schema $version).';
}

/// Eine Migration ist fehlgeschlagen; Daten und Versionsnummer sind
/// unverändert.
class SchemaMigrationException implements Exception {
  const SchemaMigrationException(this.fromVersion, this.cause);

  final int fromVersion;
  final Object cause;

  @override
  String toString() =>
      'Migration ab Schema $fromVersion fehlgeschlagen: $cause';
}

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
  _migrations = [
    _createInitialTables,
    _makePhotoPathsRelative,
    _addKitchenPlanning,
  ];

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
    if (version > currentVersion) throw SchemaTooNewException(version);
    final context = _MigrationContext(legacyDatabases);
    for (var next = version; next < currentVersion; next++) {
      try {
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
      } on Object catch (error) {
        throw SchemaMigrationException(next, error);
      }
    }
  }

  /// Tabellen und Spalten, die eine Datenbank mit Schemaversion [version]
  /// genau haben muss. Ermittelt durch Anwenden der Migrationen auf eine
  /// leere Datenbank im Speicher.
  static Map<String, Set<String>> expectedTables(int version) {
    if (version < 1 || version > currentVersion) {
      throw RangeError.range(version, 1, currentVersion, 'version');
    }
    final database = sqlite.sqlite3.openInMemory();
    try {
      final context = _MigrationContext(const []);
      for (var next = 0; next < version; next++) {
        _migrations[next](database, context);
      }
      return tablesOf(database);
    } finally {
      database.close();
    }
  }

  /// Tabellen (ohne interne `sqlite_`-Tabellen) mit ihren Spaltennamen.
  static Map<String, Set<String>> tablesOf(sqlite.Database database) {
    final names = database
        .select(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name NOT LIKE 'sqlite\\_%' ESCAPE '\\'",
        )
        .map((row) => row['name'] as String);
    return {
      for (final name in names)
        name: {
          for (final column in database.select(
            'SELECT name FROM pragma_table_info(?)',
            [name],
          ))
            column['name'] as String,
        },
    };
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
        _importLegacyRows(database, alias, table.key, table.value);
      }
    }
  }

  // Übernimmt eine Alttabelle Zeile für Zeile. Ein einzelner kaputter
  // Datensatz darf die Übernahme nicht dauerhaft blockieren: Fehlende
  // Werte werden ergänzt, unlesbare Listen als Text übernommen und Zeilen
  // ohne Kennung oder Namen übersprungen.
  static void _importLegacyRows(
    sqlite.Database database,
    String alias,
    String table,
    List<String> columns,
  ) {
    final sqlite.ResultSet rows;
    try {
      rows = database.select('SELECT * FROM "$alias".$table');
    } on sqlite.SqliteException catch (error) {
      debugPrint('FoodLog: Alttabelle $table nicht lesbar – $error');
      return;
    }
    final placeholders = List.filled(columns.length, '?').join(', ');
    final statement =
        'INSERT OR IGNORE INTO main.$table (${columns.join(', ')}) '
        'VALUES ($placeholders)';
    final now = DateTime.now().toIso8601String();
    for (final row in rows) {
      final values = [
        for (final column in columns)
          _legacyValue(
            table,
            column,
            row.containsKey(column) ? row[column] : null,
            now,
          ),
      ];
      if (values.any((value) => value == _skipRow)) continue;
      try {
        database.execute(statement, values);
      } on sqlite.SqliteException catch (error) {
        debugPrint('FoodLog: Altdatensatz in $table übersprungen – $error');
      }
    }
  }

  static const Object _skipRow = Object();

  // Pflichtspalten, ohne die ein Altdatensatz nicht sinnvoll ist.
  static const Set<String> _requiredLegacyColumns = {
    'id',
    'name',
    'title',
    'recipe_id',
    'file_path',
  };

  static const Set<String> _jsonListColumns = {
    'ingredients',
    'steps',
    'folder_ids',
  };

  static Object? _legacyValue(
    String table,
    String column,
    Object? value,
    String now,
  ) {
    if (_requiredLegacyColumns.contains(column)) {
      if (value == null || (value is String && value.trim().isEmpty)) {
        return _skipRow;
      }
      return value is String ? value : value.toString();
    }
    if (_jsonListColumns.contains(column)) return readableJsonList(value);
    switch (column) {
      case 'quantity' || 'minutes' || 'favorite' || 'completed' || 'position':
        return value is num ? value : num.tryParse('${value ?? ''}') ?? 0;
      case 'servings':
        final count = value is num ? value.round() : int.tryParse('$value');
        return count == null || count < 1 ? 1 : count;
      case 'step_index' || 'parent_id' || 'best_before':
        return value;
      case 'created_at' || 'updated_at':
        return value is String && value.isNotEmpty ? value : now;
      default:
        return value?.toString() ?? '';
    }
  }

  /// Liefert [value] als JSON-Liste. Unlesbarer Inhalt wird als Text
  /// übernommen (eine Zeile je Eintrag), statt die Übernahme abzubrechen.
  static String readableJsonList(Object? value) {
    if (value == null) return '[]';
    final text = value is String ? value : value.toString();
    try {
      final decoded = jsonDecode(text);
      if (decoded is List &&
          decoded.every((item) => item is String || item is Map)) {
        return text;
      }
    } on FormatException {
      // Kein JSON: Der Text wird unten zeilenweise übernommen.
    }
    return jsonEncode([
      for (final line in const LineSplitter().convert(text))
        if (line.trim().isNotEmpty) line.trim(),
    ]);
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

  // Version 3: Haltbarkeit (Verbrauchsdatum/MHD), Grundvorrat,
  // Nachkaufmenge, Abteilungen, „Ergibt“ mit Einheit, Zwischenüberschriften
  // in Zutatenlisten und Essensplan.
  static void _addKitchenPlanning(
    sqlite.Database database,
    _MigrationContext context,
  ) {
    // Vorrat: Kategorie wird zur Abteilung, das MHD zum Datum mit Datumsart.
    database.execute(
      'ALTER TABLE pantry_items RENAME COLUMN category TO department',
    );
    database.execute(
      'ALTER TABLE pantry_items RENAME COLUMN best_before TO expiry_date',
    );
    database.execute(
      'ALTER TABLE pantry_items ADD COLUMN date_kind TEXT NOT NULL '
      "DEFAULT 'bestBefore'",
    );
    database.execute(
      'ALTER TABLE pantry_items ADD COLUMN staple INTEGER NOT NULL DEFAULT 0',
    );
    database.execute(
      'ALTER TABLE pantry_items ADD COLUMN restock_quantity REAL NOT NULL '
      'DEFAULT 0',
    );
    for (final row in database.select(
      'SELECT id, name, department, expiry_date, quantity FROM pantry_items',
    )) {
      final legacy = Departments.fromLegacyCategory(
        row['department'] as String,
      );
      final department = legacy == Department.other
          ? Departments.suggest(row['name'] as String) ?? Department.other
          : legacy;
      database.execute(
        'UPDATE pantry_items SET department = ?, date_kind = ?, '
        'restock_quantity = ? WHERE id = ?',
        [
          department.name,
          row['expiry_date'] == null ? 'none' : 'bestBefore',
          row['quantity'],
          row['id'],
        ],
      );
    }

    // Einkaufsliste: Abteilung aus dem Vorrat oder per Stichwort.
    database.execute(
      'ALTER TABLE shopping_items ADD COLUMN department TEXT NOT NULL '
      "DEFAULT 'other'",
    );
    final pantryDepartments = <String, String>{
      for (final row in database.select(
        'SELECT name, department FROM pantry_items',
      ))
        IngredientNames.key(row['name'] as String): row['department'] as String,
    };
    for (final row in database.select('SELECT id, name FROM shopping_items')) {
      final name = row['name'] as String;
      final department =
          pantryDepartments[IngredientNames.key(name)] ??
          (Departments.suggest(name) ?? Department.other).name;
      database.execute(
        'UPDATE shopping_items SET department = ? WHERE id = ?',
        [department, row['id']],
      );
    }

    // Gemerkte Abteilungen je Artikel („aus bekannten Artikeln“).
    database.execute('''
      CREATE TABLE item_departments (
        name_key TEXT PRIMARY KEY,
        department TEXT NOT NULL
      )
    ''');

    // Rezepte: „Ergibt“ mit Einheit und Zwischenüberschriften.
    database.execute(
      'ALTER TABLE recipes RENAME COLUMN servings TO yield_count',
    );
    database.execute(
      'ALTER TABLE recipes ADD COLUMN yield_unit TEXT NOT NULL '
      "DEFAULT 'portions'",
    );
    for (final row in database.select('SELECT id, ingredients FROM recipes')) {
      // Unlesbare Zutatenlisten werden als Text übernommen, damit ein
      // einzelnes Rezept die Migration nicht blockiert.
      final List<Object?> lines;
      try {
        lines = jsonDecode(readableJsonList(row['ingredients'])) as List;
      } on Object catch (error) {
        debugPrint('FoodLog: Zutaten von ${row['id']} nicht lesbar – $error');
        continue;
      }
      final converted = [
        for (final line in lines)
          if (line is String && looksLikeHeading(line))
            {'heading': line.trim().replaceFirst(RegExp(r':\s*$'), '')}
          else
            line,
      ];
      database.execute('UPDATE recipes SET ingredients = ? WHERE id = ?', [
        jsonEncode(converted),
        row['id'],
      ]);
    }

    database.execute('''
      CREATE TABLE meal_plan (
        id TEXT PRIMARY KEY,
        date TEXT NOT NULL,
        meal TEXT NOT NULL,
        recipe_id TEXT,
        title TEXT NOT NULL,
        servings INTEGER NOT NULL,
        cooked INTEGER NOT NULL DEFAULT 0,
        UNIQUE (date, meal)
      )
    ''');
    database.execute('CREATE INDEX meal_plan_recipe ON meal_plan (recipe_id)');
  }

  /// Erkennt frühere Zwischenüberschriften, die als Zutatenzeile gespeichert
  /// wurden: kurz (höchstens vier Wörter), ohne Ziffern und Mengenangabe
  /// und mit Doppelpunkt am Ende („Teig:“) oder mit „Für den/die/das …“
  /// beginnend. „Für den Teig: 200 g Mehl“ bleibt eine Zutat, ebenso ein
  /// einzelner bekannter Artikel mit Doppelpunkt („Salz:“).
  static bool looksLikeHeading(String line) {
    final text = line.trim();
    if (text.isEmpty || RegExp(r'\d').hasMatch(text)) return false;
    final words = text.split(RegExp(r'\s+'));
    if (words.length > 4) return false;
    if (Quantities.parseLine(text).amount != null) return false;
    if (RegExp(r'^für (den|die|das) \S', caseSensitive: false).hasMatch(text)) {
      return true;
    }
    if (!text.endsWith(':')) return false;
    if (words.length == 1) {
      final name = text.substring(0, text.length - 1);
      return Departments.suggest(name) == null;
    }
    return true;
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
