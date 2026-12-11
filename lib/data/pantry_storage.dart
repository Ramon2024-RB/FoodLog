import 'package:sqlite3/sqlite3.dart' as sqlite;

import '../domain/cooking_deduction.dart';
import '../domain/departments.dart';
import '../domain/ingredient_names.dart';
import '../domain/shelf_life.dart';
import 'app_database.dart';
import 'models/pantry_item.dart';
import 'shopping_storage.dart';

/// Ergebnis eines Verbrauchs: welche Artikel dabei aufgebraucht wurden.
class ConsumeResult {
  const ConsumeResult({required this.usedUp, required this.staplesToShopping});

  /// Aufgebrauchte Artikel ohne Grundvorrat-Merker; sie wurden aus dem
  /// Vorrat entfernt und können auf die Einkaufsliste gesetzt werden.
  final List<PantryItem> usedUp;

  /// Aufgebrauchte Grundvorrat-Artikel; sie stehen mit Menge 0 weiter im
  /// Vorrat und wurden automatisch auf die Einkaufsliste gesetzt.
  final List<PantryItem> staplesToShopping;
}

/// Ergebnis von „Aufgebraucht“; enthält alles für „Rückgängig“.
class UseUpResult {
  const UseUpResult({required this.before, required this.shoppingChanges});

  /// Stand des Artikels vor dem Aufbrauchen.
  final PantryItem before;

  /// Änderungen an der Einkaufsliste (nur bei Grundvorrat).
  final List<ShoppingChange> shoppingChanges;

  bool get addedToShoppingList => shoppingChanges.isNotEmpty;
}

/// Lebensmittel im Vorrat.
class PantryStorage {
  PantryStorage({DatabaseOpener? opener})
    : _opener = opener ?? AppDatabase.shared;

  final DatabaseOpener _opener;
  AppDatabase? _database;

  static const double _epsilon = 0.00001;

  Future<void> initialize() async {
    // Eine geschlossene Verbindung (z. B. nach dem Wiederherstellen eines
    // Backups) wird durch eine neu geöffnete ersetzt.
    if (_database?.isOpen ?? false) return;
    _database = await _opener();
  }

  AppDatabase get _app {
    final database = _database;
    if (database == null || !database.isOpen) {
      throw StateError('Die Vorratsdatenbank ist nicht geöffnet.');
    }
    return database;
  }

  /// Rundet auf drei Nachkommastellen, damit sich Rechenungenauigkeiten
  /// bei wiederholtem Verbrauch nicht aufsummieren.
  static double roundQuantity(double value) => (value * 1000).round() / 1000;

  static String dateToDb(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static PantryItem _fromRow(sqlite.Row row) {
    final kind = DateKind.fromKey(row['date_kind'] as String?);
    final date = row['expiry_date'] as String?;
    return PantryItem(
      id: row['id'] as String,
      name: row['name'] as String,
      quantity: (row['quantity'] as num).toDouble(),
      unit: row['unit'] as String,
      department: Department.fromKey(row['department'] as String?),
      location: row['location'] as String,
      note: row['note'] as String,
      dateKind: kind,
      expiryDate: kind == DateKind.none || date == null
          ? null
          : DateTime.tryParse(date),
      staple: (row['staple'] as int) == 1,
      restockQuantity: (row['restock_quantity'] as num).toDouble(),
      createdAt: DateTime.parse(row['created_at'] as String),
      updatedAt: DateTime.parse(row['updated_at'] as String),
    );
  }

  /// Alle Vorratsartikel (für Abgleich und Transaktionen anderer Klassen).
  static List<PantryItem> readAll(sqlite.Database database) => database
      .select('''
        SELECT * FROM pantry_items
        ORDER BY updated_at DESC, name COLLATE NOCASE ASC
      ''')
      .map(_fromRow)
      .toList();

  /// Speichert einen Artikel und merkt sich seine Abteilung für die
  /// Einkaufsliste.
  static void write(sqlite.Database database, PantryItem item) {
    database.execute(
      '''
      INSERT OR REPLACE INTO pantry_items
        (id, name, quantity, unit, department, location, note,
         date_kind, expiry_date, staple, restock_quantity,
         created_at, updated_at)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        item.id,
        item.name,
        item.quantity,
        item.unit,
        item.department.name,
        item.location,
        item.note,
        item.dateKind.name,
        item.dateKind == DateKind.none || item.expiryDate == null
            ? null
            : dateToDb(item.expiryDate!),
        item.staple ? 1 : 0,
        item.restockQuantity,
        item.createdAt.toIso8601String(),
        item.updatedAt.toIso8601String(),
      ],
    );
    ShoppingStorage.rememberDepartment(database, item.name, item.department);
  }

  List<PantryItem> getItems() => readAll(_app.db);

  /// Speichert einen Artikel. Neue Artikel ohne Nachkaufmenge übernehmen
  /// die erfasste Menge als Nachkaufmenge.
  void save(PantryItem item) {
    final restock = item.restockQuantity > 0
        ? item.restockQuantity
        : item.quantity;
    write(_app.db, item.copyWith(restockQuantity: restock));
  }

  /// Verbraucht [amount] von [item] (in der Einheit des Artikels).
  ///
  /// Wird der Artikel dabei aufgebraucht, gilt: Grundvorrat bleibt mit
  /// Menge 0 stehen und kommt automatisch auf die Einkaufsliste; andere
  /// Artikel werden entfernt und auf Wunsch ([toShoppingList]) mit ihrer
  /// Nachkaufmenge auf die Einkaufsliste gesetzt.
  ConsumeResult consume(
    PantryItem item,
    double amount, {
    bool toShoppingList = false,
  }) {
    if (!amount.isFinite || amount <= 0) {
      throw ArgumentError('Ungültige Verbrauchsmenge.');
    }
    return _app.transaction(() {
      final result = _consume(_app.db, {item.id: amount});
      if (toShoppingList) {
        ShoppingStorage.addRestock(_app.db, result.usedUp);
      }
      return result;
    });
  }

  /// Zieht die ausgewählten Zeilen einer Vorschau vom Vorrat ab („Gekocht“).
  /// Alles geschieht in einer Transaktion.
  ConsumeResult applyDeduction(Iterable<DeductionLine> lines) {
    final amounts = <String, double>{};
    for (final line in lines) {
      amounts[line.item.id] = (amounts[line.item.id] ?? 0) + line.amount;
    }
    if (amounts.isEmpty) {
      return const ConsumeResult(usedUp: [], staplesToShopping: []);
    }
    return _app.transaction(() => _consume(_app.db, amounts));
  }

  static ConsumeResult _consume(
    sqlite.Database database,
    Map<String, double> amounts,
  ) {
    final usedUp = <PantryItem>[];
    final staples = <PantryItem>[];
    final now = DateTime.now().toIso8601String();
    for (final entry in amounts.entries) {
      final rows = database.select('SELECT * FROM pantry_items WHERE id = ?', [
        entry.key,
      ]);
      if (rows.isEmpty) {
        throw StateError('Lebensmittel nicht mehr vorhanden.');
      }
      final current = _fromRow(rows.first);
      final remaining = roundQuantity(current.quantity - entry.value);
      if (remaining > _epsilon) {
        database.execute(
          'UPDATE pantry_items SET quantity = ?, updated_at = ? WHERE id = ?',
          [remaining, now, current.id],
        );
      } else if (current.staple) {
        database.execute(
          'UPDATE pantry_items SET quantity = 0, updated_at = ? WHERE id = ?',
          [now, current.id],
        );
        staples.add(current);
      } else {
        database.execute('DELETE FROM pantry_items WHERE id = ?', [current.id]);
        usedUp.add(current);
      }
    }
    ShoppingStorage.addRestock(database, staples);
    return ConsumeResult(usedUp: usedUp, staplesToShopping: staples);
  }

  void delete(String id) {
    _app.db.execute('DELETE FROM pantry_items WHERE id = ?', [id]);
  }

  /// Stellt einen Artikel unverändert wieder her („Rückgängig“).
  void restore(PantryItem item) => write(_app.db, item);

  /// „Aufgebraucht“: Grundvorrat bleibt mit Menge 0 stehen und kommt mit
  /// der Nachkaufmenge auf die Einkaufsliste; andere Artikel werden entfernt.
  UseUpResult useUp(PantryItem item) {
    return _app.transaction(() {
      if (item.staple) {
        _app.db.execute(
          'UPDATE pantry_items SET quantity = 0, updated_at = ? WHERE id = ?',
          [DateTime.now().toIso8601String(), item.id],
        );
        return UseUpResult(
          before: item,
          shoppingChanges: ShoppingStorage.addRestock(_app.db, [item]),
        );
      }
      _app.db.execute('DELETE FROM pantry_items WHERE id = ?', [item.id]);
      return UseUpResult(before: item, shoppingChanges: const []);
    });
  }

  /// Macht „Aufgebraucht“ rückgängig.
  void undoUseUp(UseUpResult result) {
    _app.transaction(() {
      ShoppingStorage.revert(_app.db, result.shoppingChanges);
      write(_app.db, result.before);
    });
  }

  /// Setzt „Immer im Haus“ für einen Artikel.
  void setStaple(PantryItem item, bool staple) {
    _app.db.execute('UPDATE pantry_items SET staple = ? WHERE id = ?', [
      staple ? 1 : 0,
      item.id,
    ]);
  }

  /// Sucht einen Vorratsartikel mit gleichem Namen (über den Vergleichs-
  /// schlüssel) – z. B. um Abteilung oder Grundvorrat zu übernehmen.
  PantryItem? findByName(String name) {
    final key = IngredientNames.key(name);
    if (key.isEmpty) return null;
    return getItems()
        .where((item) => IngredientNames.key(item.name) == key)
        .firstOrNull;
  }
}
