import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:uuid/uuid.dart';

import '../domain/units.dart';
import 'app_database.dart';
import 'models/shopping_item.dart';

/// Einkaufsliste.
class ShoppingStorage {
  ShoppingStorage({DatabaseOpener? opener})
    : _opener = opener ?? AppDatabase.shared;

  final DatabaseOpener _opener;
  AppDatabase? _database;

  Future<void> initialize() async {
    if (_database != null) return;
    _database = await _opener();
  }

  AppDatabase get _app {
    final database = _database;
    if (database == null) {
      throw StateError('Die Einkaufsdatenbank ist nicht geöffnet.');
    }
    return database;
  }

  /// Schlüssel für „gleicher Artikel": Name ohne Groß-/Kleinschreibung und
  /// vereinheitlichte Einheit.
  static String mergeKey(String name, String unit) =>
      '${name.trim().toLowerCase()}|${Units.normalize(unit) ?? unit.trim()}';

  /// Fügt einen Artikel hinzu oder erhöht die Menge eines offenen Artikels
  /// mit gleichem Namen und gleicher Einheit.
  static void addOrMerge(
    sqlite.Database database, {
    required String name,
    required double quantity,
    required String unit,
  }) {
    final cleanName = name.trim();
    if (cleanName.isEmpty || !quantity.isFinite || quantity <= 0) {
      throw ArgumentError('Ungültiger Einkaufsartikel.');
    }
    final cleanUnit = Units.normalize(unit) ?? unit.trim();
    final now = DateTime.now().toIso8601String();
    final key = mergeKey(cleanName, cleanUnit);
    final open = database.select(
      'SELECT id, name, quantity, unit FROM shopping_items WHERE completed = 0',
    );
    final match = open
        .where(
          (row) =>
              mergeKey(row['name'] as String, row['unit'] as String) == key,
        )
        .firstOrNull;
    if (match != null) {
      database.execute(
        'UPDATE shopping_items SET quantity = ?, updated_at = ? WHERE id = ?',
        [(match['quantity'] as num).toDouble() + quantity, now, match['id']],
      );
    } else {
      database.execute(
        '''
        INSERT INTO shopping_items
          (id, name, quantity, unit, completed, created_at, updated_at)
        VALUES (?, ?, ?, ?, 0, ?, ?)
        ''',
        [const Uuid().v4(), cleanName, quantity, cleanUnit, now, now],
      );
    }
  }

  List<ShoppingItem> getItems() {
    return _app.db
        .select('''
      SELECT id, name, quantity, unit, completed, created_at, updated_at
      FROM shopping_items
      ORDER BY completed ASC, updated_at DESC, name COLLATE NOCASE ASC
    ''')
        .map(
          (row) => ShoppingItem(
            id: row['id'] as String,
            name: row['name'] as String,
            quantity: (row['quantity'] as num).toDouble(),
            unit: row['unit'] as String,
            completed: (row['completed'] as int) == 1,
            createdAt: DateTime.parse(row['created_at'] as String),
            updatedAt: DateTime.parse(row['updated_at'] as String),
          ),
        )
        .toList();
  }

  void add({
    required String name,
    required double quantity,
    required String unit,
  }) {
    addOrMerge(_app.db, name: name, quantity: quantity, unit: unit);
  }

  /// Übernimmt benötigte Mengen (z. B. fehlende Rezeptzutaten). Offene
  /// gleiche Artikel werden höchstens auf die benötigte Menge erhöht, nie
  /// verringert und nicht doppelt aufaddiert.
  ShoppingMergeResult ensureAtLeast(List<ShoppingNeed> needs) {
    return _app.transaction(() {
      final existingByKey = <String, ShoppingItem>{};
      for (final item in getItems()) {
        if (item.completed) continue;
        existingByKey.putIfAbsent(mergeKey(item.name, item.unit), () => item);
      }
      var added = 0;
      var raised = 0;
      var unchanged = 0;
      for (final need in needs) {
        final existing = existingByKey[mergeKey(need.name, need.unit)];
        if (existing == null) {
          add(name: need.name, quantity: need.quantity, unit: need.unit);
          added++;
        } else if (existing.quantity + 0.00001 < need.quantity) {
          update(
            existing.id,
            name: existing.name,
            quantity: need.quantity,
            unit: existing.unit,
          );
          raised++;
        } else {
          unchanged++;
        }
      }
      return ShoppingMergeResult(
        added: added,
        raised: raised,
        unchanged: unchanged,
      );
    });
  }

  void update(
    String id, {
    required String name,
    required double quantity,
    required String unit,
  }) {
    if (name.trim().isEmpty || !quantity.isFinite || quantity <= 0) {
      throw ArgumentError('Ungültiger Einkaufsartikel.');
    }
    _app.db.execute(
      '''
      UPDATE shopping_items
      SET name = ?, quantity = ?, unit = ?, updated_at = ? WHERE id = ?
      ''',
      [name.trim(), quantity, unit, DateTime.now().toIso8601String(), id],
    );
  }

  void setCompleted(String id, bool completed) {
    _app.db.execute(
      'UPDATE shopping_items SET completed = ?, updated_at = ? WHERE id = ?',
      [completed ? 1 : 0, DateTime.now().toIso8601String(), id],
    );
  }

  void delete(String id) {
    _app.db.execute('DELETE FROM shopping_items WHERE id = ?', [id]);
  }

  void deleteCompleted() {
    _app.db.execute('DELETE FROM shopping_items WHERE completed = 1');
  }
}
