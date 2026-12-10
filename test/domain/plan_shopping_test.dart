import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/meal_plan_entry.dart';
import 'package:foodlog/data/models/pantry_item.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/data/models/shopping_item.dart';
import 'package:foodlog/domain/departments.dart';
import 'package:foodlog/domain/plan_shopping.dart';
import 'package:foodlog/domain/shelf_life.dart';

import '../support/fixtures.dart';

final _today = DateTime(2026, 12, 10);

MealPlanEntry _entry(
  String id,
  String? recipeId,
  int servings, {
  bool cooked = false,
}) => MealPlanEntry(
  id: id,
  date: _today,
  slot: MealSlot.lunch,
  recipeId: recipeId,
  title: 'Eintrag $id',
  servings: servings,
  cooked: cooked,
);

ShoppingItem _open(String name) => ShoppingItem(
  id: name,
  name: name,
  quantity: 1,
  unit: 'Stück',
  department: Department.other,
  completed: false,
  createdAt: _today,
  updatedAt: _today,
);

List<PlanShoppingLine> _collect(
  List<MealPlanEntry> entries,
  List<Recipe> recipes, {
  List<PantryItem> pantry = const [],
  List<ShoppingItem> shopping = const [],
  bool subtractPantry = true,
}) => PlanShopping.collect(
  entries: entries,
  recipes: {for (final r in recipes) r.id: r},
  pantry: pantry,
  shopping: shopping,
  departmentFor: (name) => Departments.suggest(name) ?? Department.other,
  subtractPantry: subtractPantry,
  today: _today,
);

void main() {
  final soup = recipe(
    [
      '## Suppe',
      '2 Zwiebeln',
      '500 g Hackfleisch',
      '200 ml Sahne',
      'Salz nach Geschmack',
      '1 l Wasser',
    ],
    id: 'soup',
    yieldCount: 4,
  );
  final pasta = recipe(
    ['1 Zwiebel', '250 g Rinderhack', '2 EL Olivenöl', '0,1 l Schlagsahne'],
    id: 'pasta',
    yieldCount: 2,
  );

  test('summiert gleiche Zutaten in der Grundeinheit', () {
    final lines = _collect(
      [_entry('1', 'soup', 4), _entry('2', 'pasta', 4)],
      [soup, pasta],
    );
    final byName = {for (final l in lines) l.name: l};
    expect(byName['Zwiebeln']!.quantity, 4);
    expect(byName['Hackfleisch']!.quantity, 1000);
    expect(byName['Hackfleisch']!.quantityText, '1 kg');
    expect(byName['Sahne']!.quantity, 400);
    expect(byName.containsKey('1 l Wasser'), isFalse);
    expect(byName.containsKey('Wasser'), isFalse);
    // „nach Geschmack“ ohne Menge, aber vorgeschlagen.
    expect(byName['Salz nach Geschmack']!.quantity, 0);
    expect(lines.every((l) => l.selected), isTrue);
  });

  test('Portionen des Plans werden berücksichtigt', () {
    final lines = _collect([_entry('1', 'soup', 2)], [soup]);
    expect(lines.firstWhere((l) => l.name == 'Hackfleisch').quantity, 250);
  });

  test('gekochte Einträge, Freitexte und gelöschte Rezepte entfallen', () {
    final lines = _collect(
      [
        _entry('1', 'soup', 4, cooked: true),
        _entry('2', null, 1),
        _entry('3', 'gelöscht', 2),
      ],
      [soup],
    );
    expect(lines, isEmpty);
  });

  test('Vorrat wird abgezogen, Grundvorrat und Liste vorab abgewählt', () {
    final lines = _collect(
      [_entry('1', 'pasta', 2)],
      [pasta],
      pantry: [
        pantryItem('Hackfleisch', 100, 'g'),
        pantryItem('Zwiebeln', 1, 'kg'),
        pantryItem('Öl', 0, 'ml', staple: true),
      ],
      shopping: [_open('Sahne')],
    );
    final byName = {for (final l in lines) l.name: l};
    final meat = byName['Rinderhack']!;
    expect(meat.quantity, 150);
    expect(meat.selected, isTrue);
    expect(meat.subtitle, 'Im Vorrat: 100 g');
    final onion = byName['Zwiebel']!;
    expect(onion.reason, PlanLineReason.inPantry);
    expect(onion.selected, isFalse);
    expect(byName['Olivenöl']!.reason, PlanLineReason.staple);
    expect(byName['Olivenöl']!.subtitle, 'Immer im Haus');
    expect(byName['Schlagsahne']!.reason, PlanLineReason.onList);
  });

  test('ohne Vorratsabzug bleibt die volle Menge', () {
    final lines = _collect(
      [_entry('1', 'pasta', 2)],
      [pasta],
      pantry: [pantryItem('Hackfleisch', 100, 'g')],
      subtractPantry: false,
    );
    expect(lines.firstWhere((l) => l.name == 'Rinderhack').quantity, 250);
  });

  test('Ware mit überschrittenem Verbrauchsdatum wird nicht abgezogen', () {
    final lines = _collect(
      [_entry('1', 'pasta', 2)],
      [pasta],
      pantry: [
        pantryItem(
          'Hack',
          500,
          'g',
          dateKind: DateKind.useBy,
          date: DateTime(2026, 12, 1),
        ),
      ],
    );
    expect(lines.firstWhere((l) => l.name == 'Rinderhack').quantity, 250);
  });

  test('nach Abteilung sortiert, Ergebnis als Einkaufsbedarf', () {
    final lines = _collect([_entry('1', 'pasta', 2)], [pasta]);
    final departments = lines.map((l) => l.department.index).toList();
    expect(departments, [...departments]..sort());
    final need = lines.firstWhere((l) => l.name == 'Rinderhack').toNeed();
    expect(need.quantity, 250);
    expect(need.unit, 'g');
    expect(need.placeholder, isFalse);
  });
}
