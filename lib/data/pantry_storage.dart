import 'app_database.dart';
import 'models/pantry_item.dart';
import 'shopping_storage.dart';

/// Lebensmittel im Vorrat.
class PantryStorage {
  PantryStorage({DatabaseOpener? opener})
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
      throw StateError('Die Vorratsdatenbank ist nicht geöffnet.');
    }
    return database;
  }

  /// Rundet auf drei Nachkommastellen, damit sich Rechenungenauigkeiten
  /// bei wiederholtem Verbrauch nicht aufsummieren.
  static double roundQuantity(double value) => (value * 1000).round() / 1000;

  static String _dateToDb(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  List<PantryItem> getItems() {
    final rows = _app.db.select('''
      SELECT id, name, quantity, unit, category, location, note,
             best_before, created_at, updated_at
      FROM pantry_items
      ORDER BY updated_at DESC, name COLLATE NOCASE ASC
    ''');
    return rows.map((row) {
      final bestBefore = row['best_before'] as String?;
      return PantryItem(
        id: row['id'] as String,
        name: row['name'] as String,
        quantity: (row['quantity'] as num).toDouble(),
        unit: row['unit'] as String,
        category: row['category'] as String,
        location: row['location'] as String,
        note: row['note'] as String,
        bestBefore: bestBefore == null ? null : DateTime.tryParse(bestBefore),
        createdAt: DateTime.parse(row['created_at'] as String),
        updatedAt: DateTime.parse(row['updated_at'] as String),
      );
    }).toList();
  }

  void save(PantryItem item) {
    _app.db.execute(
      '''
      INSERT OR REPLACE INTO pantry_items
        (id, name, quantity, unit, category, location,
         note, best_before, created_at, updated_at)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        item.id,
        item.name,
        item.quantity,
        item.unit,
        item.category,
        item.location,
        item.note,
        item.bestBefore == null ? null : _dateToDb(item.bestBefore!),
        item.createdAt.toIso8601String(),
        item.updatedAt.toIso8601String(),
      ],
    );
  }

  /// Verbraucht [amount] von [item]. Ist der Vorrat danach leer, wird der
  /// Eintrag entfernt und auf Wunsch auf die Einkaufsliste gesetzt.
  /// Alles geschieht in einer Transaktion; bei Fehlern bleibt alles
  /// unverändert.
  void consume(PantryItem item, double amount, {bool toShoppingList = false}) {
    if (!amount.isFinite || amount <= 0) {
      throw ArgumentError('Ungültige Verbrauchsmenge.');
    }
    final database = _app.db;
    _app.transaction(() {
      final rows = database.select(
        'SELECT quantity FROM pantry_items WHERE id = ?',
        [item.id],
      );
      if (rows.isEmpty) {
        throw StateError('Lebensmittel nicht mehr vorhanden.');
      }
      final current = (rows.first['quantity'] as num).toDouble();
      final remaining = roundQuantity(current - amount);
      if (remaining <= 0) {
        database.execute('DELETE FROM pantry_items WHERE id = ?', [item.id]);
        if (toShoppingList) {
          ShoppingStorage.addOrMerge(
            database,
            name: item.name,
            quantity: current,
            unit: item.unit,
          );
        }
      } else {
        database.execute(
          'UPDATE pantry_items SET quantity = ?, updated_at = ? WHERE id = ?',
          [remaining, DateTime.now().toIso8601String(), item.id],
        );
      }
    });
  }

  void delete(String id) {
    _app.db.execute('DELETE FROM pantry_items WHERE id = ?', [id]);
  }
}
