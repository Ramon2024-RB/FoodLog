import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:uuid/uuid.dart';

import '../domain/shelf_life.dart';
import 'app_database.dart';
import 'models/meal_plan_entry.dart';
import 'models/recipe.dart';
import 'pantry_storage.dart';

/// Was beim Verschieben auf einen belegten Platz passiert.
enum MoveConflict {
  /// Der Eintrag am Ziel wird gelöscht.
  replace,

  /// Beide Einträge tauschen ihre Plätze.
  swap,
}

/// Essensplan: je Tag und Mahlzeit (Mittag, Abend) höchstens ein Eintrag.
class MealPlanStorage {
  MealPlanStorage({DatabaseOpener? opener})
    : _opener = opener ?? AppDatabase.shared;

  final DatabaseOpener _opener;
  AppDatabase? _database;

  Future<void> initialize() async {
    // Eine geschlossene Verbindung (z. B. nach dem Wiederherstellen eines
    // Backups) wird durch eine neu geöffnete ersetzt.
    if (_database?.isOpen ?? false) return;
    _database = await _opener();
  }

  AppDatabase get _app {
    final database = _database;
    if (database == null || !database.isOpen) {
      throw StateError('Der Essensplan ist nicht geöffnet.');
    }
    return database;
  }

  static MealPlanEntry _fromRow(sqlite.Row row) => MealPlanEntry(
    id: row['id'] as String,
    date: DateTime.parse(row['date'] as String),
    slot: MealSlot.fromKey(row['meal'] as String),
    recipeId: row['recipe_id'] as String?,
    title: row['title'] as String,
    servings: row['servings'] as int,
    cooked: (row['cooked'] as int) == 1,
  );

  /// Einträge von [from] bis einschließlich [to], nach Datum und Mahlzeit.
  List<MealPlanEntry> getEntries(DateTime from, DateTime to) {
    final entries = _app.db
        .select(
          'SELECT * FROM meal_plan WHERE date >= ? AND date <= ? ORDER BY date',
          [PantryStorage.dateToDb(from), PantryStorage.dateToDb(to)],
        )
        .map(_fromRow)
        .toList();
    entries.sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      return byDate != 0 ? byDate : a.slot.index.compareTo(b.slot.index);
    });
    return entries;
  }

  /// `true`, sobald irgendwann etwas geplant wurde.
  bool hasAnyEntry() =>
      _app.db.select('SELECT 1 FROM meal_plan LIMIT 1').isNotEmpty;

  MealPlanEntry? _entryAt(DateTime date, MealSlot slot) {
    final rows = _app.db.select(
      'SELECT * FROM meal_plan WHERE date = ? AND meal = ?',
      [PantryStorage.dateToDb(date), slot.name],
    );
    return rows.isEmpty ? null : _fromRow(rows.first);
  }

  void _write(MealPlanEntry entry) {
    _app.db.execute(
      '''
      INSERT OR REPLACE INTO meal_plan
        (id, date, meal, recipe_id, title, servings, cooked)
      VALUES (?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        entry.id,
        PantryStorage.dateToDb(entry.date),
        entry.slot.name,
        entry.recipeId,
        entry.title,
        entry.servings,
        entry.cooked ? 1 : 0,
      ],
    );
  }

  MealPlanEntry _place(
    DateTime date,
    MealSlot slot,
    String? recipeId,
    String title,
    int servings,
  ) {
    if (title.trim().isEmpty || servings < 1) {
      throw ArgumentError('Ungültiger Eintrag im Essensplan.');
    }
    final entry = MealPlanEntry(
      id: const Uuid().v4(),
      date: ShelfLife.dateOnly(date),
      slot: slot,
      recipeId: recipeId,
      title: title.trim(),
      servings: servings,
      cooked: false,
    );
    _app.transaction(() {
      _app.db.execute('DELETE FROM meal_plan WHERE date = ? AND meal = ?', [
        PantryStorage.dateToDb(entry.date),
        slot.name,
      ]);
      _write(entry);
    });
    return entry;
  }

  /// Plant [recipe] mit [servings] ein; ein vorhandener Eintrag auf diesem
  /// Platz wird ersetzt.
  MealPlanEntry assignRecipe(
    DateTime date,
    MealSlot slot,
    Recipe recipe,
    int servings,
  ) => _place(date, slot, recipe.id, recipe.title, servings);

  /// Plant einen Freitext („Reste“, „Auswärts“) ein.
  MealPlanEntry assignText(DateTime date, MealSlot slot, String title) =>
      _place(date, slot, null, title, 1);

  void setServings(String id, int servings) {
    if (servings < 1) throw ArgumentError('Mindestens 1.');
    _app.db.execute('UPDATE meal_plan SET servings = ? WHERE id = ?', [
      servings,
      id,
    ]);
  }

  void setCooked(String id, bool cooked) {
    _app.db.execute('UPDATE meal_plan SET cooked = ? WHERE id = ?', [
      cooked ? 1 : 0,
      id,
    ]);
  }

  void delete(String id) {
    _app.db.execute('DELETE FROM meal_plan WHERE id = ?', [id]);
  }

  /// Stellt einen gelöschten Eintrag wieder her („Rückgängig“), sofern sein
  /// Platz noch frei ist.
  bool restore(MealPlanEntry entry) {
    if (_entryAt(entry.date, entry.slot) != null) return false;
    _write(entry);
    return true;
  }

  /// `true`, wenn am Ziel schon ein anderer Eintrag steht.
  bool isOccupied(MealPlanEntry entry, DateTime date, MealSlot slot) {
    final target = _entryAt(date, slot);
    return target != null && target.id != entry.id;
  }

  /// Verschiebt [entry]. Ist das Ziel belegt, entscheidet [conflict].
  void move(
    MealPlanEntry entry,
    DateTime date,
    MealSlot slot, {
    MoveConflict conflict = MoveConflict.replace,
  }) {
    final day = ShelfLife.dateOnly(date);
    _app.transaction(() {
      final target = _entryAt(day, slot);
      _app.db.execute('DELETE FROM meal_plan WHERE id = ?', [entry.id]);
      if (target != null && target.id != entry.id) {
        _app.db.execute('DELETE FROM meal_plan WHERE id = ?', [target.id]);
        if (conflict == MoveConflict.swap) {
          _write(target.copyWith(date: entry.date, slot: entry.slot));
        }
      }
      _write(entry.copyWith(date: day, slot: slot));
    });
  }
}
