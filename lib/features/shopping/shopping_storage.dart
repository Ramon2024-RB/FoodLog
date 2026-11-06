import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:uuid/uuid.dart';

// FoodLog 0.8: gemeinsame Einkaufsliste in der vorhandenen Vorratsdatenbank.
// Die Tabelle pantry_items wird nicht verändert.
class ShoppingItem {
  const ShoppingItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.completed,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final double quantity;
  final String unit;
  final bool completed;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class ShoppingStorage {
  sqlite.Database? _database;

  static void ensureSchema(sqlite.Database database) {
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
  }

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
    ensureSchema(database);
    final now = DateTime.now().toIso8601String();
    final rows = database.select('''
      SELECT id, quantity FROM shopping_items
      WHERE name = ? COLLATE NOCASE AND unit = ? AND completed = 0
      LIMIT 1
    ''', [cleanName, unit]);
    if (rows.isNotEmpty) {
      database.execute('''
        UPDATE shopping_items SET quantity = ?, updated_at = ? WHERE id = ?
      ''', [
        (rows.first['quantity'] as num).toDouble() + quantity,
        now,
        rows.first['id'] as String,
      ]);
    } else {
      database.execute('''
        INSERT INTO shopping_items
          (id, name, quantity, unit, completed, created_at, updated_at)
        VALUES (?, ?, ?, ?, 0, ?, ?)
      ''', [const Uuid().v4(), cleanName, quantity, unit, now, now]);
    }
  }

  Future<void> initialize() async {
    if (_database != null) return;
    final directory = await getApplicationDocumentsDirectory();
    final file = p.join(directory.path, 'foodlog_pantry.db');
    final database = sqlite.sqlite3.open(file);
    try {
      ensureSchema(database);
      _database = database;
    } catch (_) {
      database.close();
      rethrow;
    }
  }

  sqlite.Database get _db {
    final db = _database;
    if (db == null) throw StateError('Einkaufsdatenbank nicht geöffnet.');
    return db;
  }

  List<ShoppingItem> getItems() {
    return _db.select('''
      SELECT id, name, quantity, unit, completed, created_at, updated_at
      FROM shopping_items
      ORDER BY completed ASC, updated_at DESC, name COLLATE NOCASE ASC
    ''').map((row) {
      return ShoppingItem(
        id: row['id'] as String,
        name: row['name'] as String,
        quantity: (row['quantity'] as num).toDouble(),
        unit: row['unit'] as String,
        completed: (row['completed'] as int) == 1,
        createdAt: DateTime.parse(row['created_at'] as String),
        updatedAt: DateTime.parse(row['updated_at'] as String),
      );
    }).toList();
  }

  void add({required String name, required double quantity, required String unit}) {
    addOrMerge(_db, name: name, quantity: quantity, unit: unit);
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
    _db.execute('''
      UPDATE shopping_items
      SET name = ?, quantity = ?, unit = ?, updated_at = ? WHERE id = ?
    ''', [
      name.trim(), quantity, unit, DateTime.now().toIso8601String(), id,
    ]);
  }

  void setCompleted(String id, bool completed) {
    _db.execute('''
      UPDATE shopping_items SET completed = ?, updated_at = ? WHERE id = ?
    ''', [completed ? 1 : 0, DateTime.now().toIso8601String(), id]);
  }

  void delete(String id) {
    _db.execute('DELETE FROM shopping_items WHERE id = ?', [id]);
  }

  void deleteCompleted() {
    _db.execute('DELETE FROM shopping_items WHERE completed = 1');
  }

  void dispose() {
    _database?.close();
    _database = null;
  }
}
