import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:uuid/uuid.dart';

import '../domain/conversions.dart';
import '../domain/departments.dart';
import '../domain/ingredient_matcher.dart';
import '../domain/ingredient_names.dart';
import '../domain/shelf_life.dart';
import '../domain/units.dart';
import 'app_database.dart';
import 'models/pantry_item.dart';
import 'models/shopping_item.dart';
import 'pantry_storage.dart';

/// Datum für einen gekauften Artikel, der in den Vorrat übernommen wird.
class PurchaseDate {
  const PurchaseDate(this.kind, this.date);

  static const PurchaseDate none = PurchaseDate(DateKind.none, null);

  final DateKind kind;
  final DateTime? date;
}

/// Eine Änderung an der Einkaufsliste, die sich rückgängig machen lässt:
/// [before] ist der vorherige Stand des Artikels oder `null`, wenn er neu
/// angelegt wurde.
class ShoppingChange {
  const ShoppingChange(this.id, this.before);

  final String id;
  final ShoppingItem? before;
}

/// Ergebnis von „In den Vorrat übernehmen“; enthält alles für
/// „Rückgängig“.
class PantryTransfer {
  const PantryTransfer({required this.items, required this.pantryChanges});

  /// Übernommene Artikel der Einkaufsliste (vor dem Entfernen).
  final List<ShoppingItem> items;

  /// Änderungen am Vorrat in der Reihenfolge des Übernehmens.
  final List<PantryChange> pantryChanges;

  int get count => items.length;
}

/// Eine Änderung am Vorrat, die sich rückgängig machen lässt: [before] ist
/// der vorherige Stand des Artikels oder `null`, wenn er neu angelegt wurde.
class PantryChange {
  const PantryChange(this.id, this.before);

  final String id;
  final PantryItem? before;
}

/// Einkaufsliste.
class ShoppingStorage {
  ShoppingStorage({DatabaseOpener? opener})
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
      throw StateError('Die Einkaufsdatenbank ist nicht geöffnet.');
    }
    return database;
  }

  static ShoppingItem _fromRow(sqlite.Row row) => ShoppingItem(
    id: row['id'] as String,
    name: row['name'] as String,
    quantity: (row['quantity'] as num).toDouble(),
    unit: row['unit'] as String,
    department: Department.fromKey(row['department'] as String?),
    completed: (row['completed'] as int) == 1,
    createdAt: DateTime.parse(row['created_at'] as String),
    updatedAt: DateTime.parse(row['updated_at'] as String),
  );

  static List<ShoppingItem> readAll(sqlite.Database database) => database
      .select('''
        SELECT * FROM shopping_items
        ORDER BY completed ASC, updated_at DESC, name COLLATE NOCASE ASC
      ''')
      .map(_fromRow)
      .toList();

  /// Schreibt einen Artikel unverändert (z. B. beim Rückgängigmachen).
  static void write(sqlite.Database database, ShoppingItem item) {
    database.execute(
      '''
      INSERT OR REPLACE INTO shopping_items
        (id, name, quantity, unit, department, completed,
         created_at, updated_at)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        item.id,
        item.name,
        item.quantity,
        item.unit,
        item.department.name,
        item.completed ? 1 : 0,
        item.createdAt.toIso8601String(),
        item.updatedAt.toIso8601String(),
      ],
    );
  }

  /// Nimmt Änderungen in umgekehrter Reihenfolge zurück.
  static void revert(sqlite.Database database, List<ShoppingChange> changes) {
    for (final change in changes.reversed) {
      final before = change.before;
      if (before == null) {
        database.execute('DELETE FROM shopping_items WHERE id = ?', [
          change.id,
        ]);
      } else {
        write(database, before);
      }
    }
  }

  /// Merkt sich die Abteilung eines Artikels für spätere Einträge.
  static void rememberDepartment(
    sqlite.Database database,
    String name,
    Department department,
  ) {
    final key = IngredientNames.key(name);
    if (key.isEmpty) return;
    database.execute(
      'INSERT OR REPLACE INTO item_departments (name_key, department) '
      'VALUES (?, ?)',
      [key, department.name],
    );
  }

  /// Abteilung für einen Artikel: zuerst gemerkte Zuordnung, dann ein
  /// gleichnamiger Vorratsartikel, dann Stichwortliste, sonst „Sonstiges“.
  static Department departmentFor(sqlite.Database database, String name) {
    final key = IngredientNames.key(name);
    if (key.isNotEmpty) {
      final remembered = database.select(
        'SELECT department FROM item_departments WHERE name_key = ?',
        [key],
      );
      if (remembered.isNotEmpty) {
        return Department.fromKey(remembered.first['department'] as String);
      }
      for (final row in database.select(
        'SELECT name, department FROM pantry_items',
      )) {
        if (IngredientNames.key(row['name'] as String) == key) {
          return Department.fromKey(row['department'] as String);
        }
      }
    }
    return Departments.suggest(name) ?? Department.other;
  }

  /// Menge in einheitlicher Grundeinheit (g, ml oder Zähleinheit).
  static ({double quantity, String unit}) _normalized(
    double quantity,
    String unit,
    String key,
  ) {
    final canonical = Units.normalize(unit) ?? unit.trim();
    if (quantity <= 0) {
      return (quantity: 0, unit: canonical.isEmpty ? Units.piece : canonical);
    }
    final base = IngredientMatcher.shoppingQuantity(quantity, canonical, key);
    return (quantity: base.value, unit: base.unit);
  }

  /// Offener Artikel mit gleichem Namen (Synonyme, Singular/Plural) und
  /// umrechenbarer Einheit.
  static ShoppingItem? _openMatch(
    sqlite.Database database,
    String key,
    String unit,
  ) {
    for (final item in readAll(database)) {
      if (item.completed || IngredientNames.key(item.name) != key) continue;
      if (!item.hasQuantity) return item;
      if (IngredientConversions.convert(1, unit, item.unit, key) != null) {
        return item;
      }
    }
    return null;
  }

  /// Fügt einen Artikel hinzu. Steht derselbe Artikel schon offen auf der
  /// Liste, werden die Mengen in der Grundeinheit summiert.
  /// [quantity] 0 bedeutet „ohne Mengenangabe“. Liefert die Änderung oder
  /// `null`, wenn die Liste unverändert blieb.
  static ShoppingChange? addOrMerge(
    sqlite.Database database, {
    required String name,
    required double quantity,
    required String unit,
    Department? department,
  }) {
    final cleanName = name.trim();
    if (cleanName.isEmpty || !quantity.isFinite || quantity < 0) {
      throw ArgumentError('Ungültiger Einkaufsartikel.');
    }
    final key = IngredientNames.key(cleanName);
    final added = _normalized(quantity, unit, key);
    final now = DateTime.now().toIso8601String();
    final match = key.isEmpty ? null : _openMatch(database, key, added.unit);
    if (match != null) {
      if (added.quantity <= 0) return null;
      final double total;
      final String totalUnit;
      if (!match.hasQuantity) {
        total = added.quantity;
        totalUnit = added.unit;
      } else {
        final converted = IngredientConversions.convert(
          added.quantity,
          added.unit,
          match.unit,
          key,
        )!;
        final sum = _normalized(match.quantity + converted, match.unit, key);
        total = sum.quantity;
        totalUnit = sum.unit;
      }
      database.execute(
        'UPDATE shopping_items SET quantity = ?, unit = ?, updated_at = ? '
        'WHERE id = ?',
        [PantryStorage.roundQuantity(total), totalUnit, now, match.id],
      );
      return ShoppingChange(match.id, match);
    }
    final id = const Uuid().v4();
    database.execute(
      '''
      INSERT INTO shopping_items
        (id, name, quantity, unit, department, completed,
         created_at, updated_at)
      VALUES (?, ?, ?, ?, ?, 0, ?, ?)
      ''',
      [
        id,
        cleanName,
        PantryStorage.roundQuantity(added.quantity),
        added.unit,
        (department ?? departmentFor(database, cleanName)).name,
        now,
        now,
      ],
    );
    return ShoppingChange(id, null);
  }

  /// Setzt aufgebrauchte Vorratsartikel mit ihrer Nachkaufmenge (der zuerst
  /// erfassten Menge bzw. Packungsgröße) auf die Liste.
  static List<ShoppingChange> addRestock(
    sqlite.Database database,
    Iterable<PantryItem> items,
  ) {
    return [
      for (final item in items)
        ?addOrMerge(
          database,
          name: item.name,
          quantity: item.effectiveRestockQuantity,
          unit: item.unit,
          department: item.department,
        ),
    ];
  }

  List<ShoppingItem> getItems() => readAll(_app.db);

  /// Abteilungsvorschlag für einen neuen Artikel.
  Department suggestDepartment(String name) => departmentFor(_app.db, name);

  /// Fügt einen Artikel hinzu und liefert die Änderung für „Rückgängig“.
  ShoppingChange? add({
    required String name,
    required double quantity,
    required String unit,
    Department? department,
  }) {
    return _app.transaction(
      () => addOrMerge(
        _app.db,
        name: name,
        quantity: quantity,
        unit: unit,
        department: department,
      ),
    );
  }

  /// Fügt mehrere Artikel in einer Transaktion hinzu (Mengen summiert).
  void addAll(Iterable<ShoppingNeed> needs) {
    _app.transaction(() {
      for (final need in needs) {
        addOrMerge(
          _app.db,
          name: need.name,
          quantity: need.placeholder ? 0 : need.quantity,
          unit: need.unit,
        );
      }
    });
  }

  /// Setzt aufgebrauchte Artikel mit ihrer Nachkaufmenge auf die Liste.
  void addRestockItems(Iterable<PantryItem> items) {
    _app.transaction(() => addRestock(_app.db, items));
  }

  /// Übernimmt benötigte Mengen (z. B. fehlende Rezeptzutaten). Offene
  /// gleiche Artikel werden höchstens auf die benötigte Menge erhöht, nie
  /// verringert und nicht doppelt aufaddiert.
  ShoppingMergeResult ensureAtLeast(List<ShoppingNeed> needs) {
    return _app.transaction(() {
      final database = _app.db;
      var added = 0;
      var raised = 0;
      var unchanged = 0;
      for (final need in needs) {
        final key = IngredientNames.key(need.name);
        final wanted = _normalized(
          need.placeholder ? 0 : need.quantity,
          need.unit,
          key,
        );
        final existing = key.isEmpty
            ? null
            : _openMatch(database, key, wanted.unit);
        if (existing == null) {
          addOrMerge(
            database,
            name: need.name,
            quantity: wanted.quantity,
            unit: wanted.unit,
          );
          added++;
          continue;
        }
        final have = existing.hasQuantity
            ? IngredientConversions.convert(
                existing.quantity,
                existing.unit,
                wanted.unit,
                key,
              )!
            : 0.0;
        if (wanted.quantity > 0 && have + _epsilon < wanted.quantity) {
          database.execute(
            'UPDATE shopping_items SET quantity = ?, unit = ?, updated_at = ? '
            'WHERE id = ?',
            [
              wanted.quantity,
              wanted.unit,
              DateTime.now().toIso8601String(),
              existing.id,
            ],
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
    if (name.trim().isEmpty || !quantity.isFinite || quantity < 0) {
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

  /// Ändert die Abteilung und merkt sie sich für diesen Artikel.
  void setDepartment(ShoppingItem item, Department department) {
    _app.transaction(() {
      _app.db.execute('UPDATE shopping_items SET department = ? WHERE id = ?', [
        department.name,
        item.id,
      ]);
      rememberDepartment(_app.db, item.name, department);
    });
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

  /// Stellt einen gelöschten Artikel mit allen Angaben wieder her – auch den
  /// Erledigt-Status („Rückgängig“).
  void restore(ShoppingItem item) => write(_app.db, item);

  /// Nimmt Änderungen zurück, z. B. nach „Aufgebraucht“ im Vorrat.
  void undo(List<ShoppingChange> changes) {
    if (changes.isEmpty) return;
    _app.transaction(() => revert(_app.db, changes));
  }

  void deleteCompleted() {
    _app.db.execute('DELETE FROM shopping_items WHERE completed = 1');
  }

  void deleteAll() {
    // Mit WHERE, damit SQLite die Löschung nicht als „Truncate“ ausführt –
    // nur so wird sie an die Änderungsmeldung der Datenbank gemeldet.
    _app.db.execute('DELETE FROM shopping_items WHERE 1');
  }

  /// Übernimmt alle abgehakten Artikel in den Vorrat und entfernt sie von
  /// der Liste. [dates] enthält je Artikel-ID das abgefragte Datum (für
  /// frische Ware); fehlt ein Eintrag, wird kein Datum gespeichert.
  ///
  /// Grundvorrat-Artikel und gleichnamige Artikel ohne Datum werden
  /// aufgefüllt; alles andere wird als eigener Eintrag angelegt, damit
  /// unterschiedliche Haltbarkeiten getrennt bleiben.
  PantryTransfer transferCompletedToPantry({
    Map<String, PurchaseDate> dates = const {},
  }) {
    return _app.transaction(() {
      final database = _app.db;
      final completed = readAll(database)
          .where((item) => item.completed)
          .toList();
      final pantryChanges = <PantryChange>[];
      final now = DateTime.now();
      for (final item in completed) {
        final purchase = dates[item.id] ?? PurchaseDate.none;
        final key = IngredientNames.key(item.name);
        final quantity = item.hasQuantity ? item.quantity : 1.0;
        final unit = item.hasQuantity ? item.unit : Units.piece;
        final target = PantryStorage.readAll(database).where((existing) {
          if (IngredientNames.key(existing.name) != key || key.isEmpty) {
            return false;
          }
          if (IngredientConversions.convert(1, unit, existing.unit, key) ==
              null) {
            return false;
          }
          return existing.staple ||
              (purchase.kind == DateKind.none &&
                  existing.dateKind == DateKind.none);
        }).firstOrNull;
        if (target != null) {
          final added = IngredientConversions.convert(
            quantity,
            unit,
            target.unit,
            key,
          )!;
          pantryChanges.add(PantryChange(target.id, target));
          PantryStorage.write(
            database,
            target.copyWith(
              quantity: PantryStorage.roundQuantity(target.quantity + added),
              dateKind: purchase.kind == DateKind.none
                  ? target.dateKind
                  : purchase.kind,
              // Neu gekaufte Ware: Das alte Datum gilt nicht mehr. Ohne
              // abgefragtes Datum wird es entfernt.
              expiryDate: purchase.date,
              clearExpiryDate: purchase.date == null,
            ),
          );
        } else {
          final id = const Uuid().v4();
          pantryChanges.add(PantryChange(id, null));
          PantryStorage.write(
            database,
            PantryItem(
              id: id,
              name: item.name,
              quantity: quantity,
              unit: unit,
              department: item.department,
              location: item.department.suggestedLocation,
              note: '',
              dateKind: purchase.date == null ? DateKind.none : purchase.kind,
              expiryDate: purchase.date,
              staple: false,
              restockQuantity: quantity,
              createdAt: now,
              updatedAt: now,
            ),
          );
        }
        database.execute('DELETE FROM shopping_items WHERE id = ?', [item.id]);
      }
      return PantryTransfer(items: completed, pantryChanges: pantryChanges);
    });
  }

  /// Macht „In den Vorrat übernehmen“ rückgängig: Neue Vorratseinträge
  /// werden entfernt, aufgefüllte erhalten ihren vorherigen Stand, und die
  /// Artikel stehen wieder abgehakt auf der Liste.
  void undoTransfer(PantryTransfer transfer) {
    _app.transaction(() {
      final database = _app.db;
      for (final change in transfer.pantryChanges.reversed) {
        final before = change.before;
        if (before == null) {
          database.execute('DELETE FROM pantry_items WHERE id = ?', [
            change.id,
          ]);
        } else {
          PantryStorage.write(database, before);
        }
      }
      for (final item in transfer.items) {
        write(database, item);
      }
    });
  }
}
