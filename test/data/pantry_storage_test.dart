import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/pantry_item.dart';
import 'package:foodlog/data/pantry_storage.dart';
import 'package:foodlog/data/shopping_storage.dart';
import 'package:foodlog/domain/cooking_deduction.dart';
import 'package:foodlog/domain/departments.dart';
import 'package:foodlog/domain/shelf_life.dart';

import '../support/fixtures.dart';
import '../support/temp_database.dart';

PantryItem _item(String name, double quantity, String unit) => pantryItem(
  name,
  quantity,
  unit,
  id: 'id-$name',
  dateKind: DateKind.bestBefore,
  date: DateTime(2026, 12, 24),
);

void main() {
  late TempDatabase temp;
  late PantryStorage pantry;
  late ShoppingStorage shopping;

  setUp(() async {
    temp = TempDatabase.create();
    pantry = PantryStorage(opener: temp.opener);
    shopping = ShoppingStorage(opener: temp.opener);
    await pantry.initialize();
    await shopping.initialize();
  });

  tearDown(() => temp.dispose());

  test('Speichern und Laden erhält alle Felder', () {
    pantry.save(_item('Reis', 1.5, 'kg'));
    final loaded = pantry.getItems().single;
    expect(loaded.name, 'Reis');
    expect(loaded.quantity, 1.5);
    expect(loaded.unit, 'kg');
    expect(loaded.expiryDate, DateTime(2026, 12, 24));
    expect(loaded.dateKind, DateKind.bestBefore);
  });

  test('Teilverbrauch verringert die Menge ohne Rundungsfehler', () {
    final milk = _item('Milch', 1, 'l');
    pantry.save(milk);
    pantry.consume(milk, 0.1);
    pantry.consume(milk, 0.2);
    expect(pantry.getItems().single.quantity, 0.7);
    expect(shopping.getItems(), isEmpty);
  });

  test('Aufbrauchen entfernt den Eintrag und setzt ihn auf Wunsch auf die '
      'Einkaufsliste', () {
    final eggs = _item('Eier', 4, 'Stück');
    pantry.save(eggs);
    final result = pantry.consume(eggs, 4, toShoppingList: true);
    expect(pantry.getItems(), isEmpty);
    expect(result.usedUp.single.name, 'Eier');
    final need = shopping.getItems().single;
    expect(need.name, 'Eier');
    expect(need.quantity, 4);
    expect(need.unit, 'Stück');
  });

  test('Nachkaufmenge ist die zuerst erfasste Menge, nicht der Rest', () {
    pantry.save(_item('Milch', 1, 'l'));
    final milk = pantry.getItems().single;
    expect(milk.restockQuantity, 1);
    pantry.consume(milk, 0.8);
    final rest = pantry.getItems().single;
    expect(rest.quantity, closeTo(0.2, 1e-9));
    pantry.consume(rest, 0.2, toShoppingList: true);
    final need = shopping.getItems().single;
    expect(need.quantity, 1000);
    expect(need.unit, 'ml');
  });

  test(
    'Grundvorrat bleibt mit Menge 0 und kommt automatisch auf die Liste',
    () {
      pantry.save(pantryItem('Salz', 500, 'g', staple: true, restock: 500));
      final salt = pantry.getItems().single;
      final result = pantry.consume(salt, 500);
      expect(result.usedUp, isEmpty);
      expect(result.staplesToShopping.single.name, 'Salz');
      final kept = pantry.getItems().single;
      expect(kept.quantity, 0);
      expect(kept.staple, isTrue);
      expect(shopping.getItems().single.quantity, 500);
    },
  );

  test('Vorratsabzug aus der Vorschau in einer Transaktion', () {
    pantry.save(pantryItem('Mehl', 1000, 'g'));
    pantry.save(pantryItem('Eier', 2, 'Stück'));
    pantry.save(pantryItem('Öl', 50, 'ml', staple: true));
    final plan = CookingDeduction.plan(
      recipe(['250 g Mehl', '2 Eier', '50 ml Öl']),
      2,
      pantry.getItems(),
    );
    final result = pantry.applyDeduction(plan.lines);
    expect(result.usedUp.single.name, 'Eier');
    expect(result.staplesToShopping.single.name, 'Öl');
    final left = {for (final i in pantry.getItems()) i.name: i.quantity};
    expect(left, {'Mehl': 750, 'Öl': 0});
    // Nur der Grundvorrat steht automatisch auf der Liste.
    expect(shopping.getItems().single.name, 'Öl');
    expect(pantry.applyDeduction(const []).usedUp, isEmpty);
  });

  test('Abteilung wird für die Einkaufsliste gemerkt', () {
    pantry.save(
      pantryItem('Haferdrink', 1, 'l', department: Department.chilled),
    );
    shopping.add(name: 'Haferdrink', quantity: 1, unit: 'l');
    expect(shopping.getItems().single.department, Department.chilled);
    expect(pantry.findByName('haferdrinks')!.name, 'Haferdrink');
  });

  test('Aufbrauchen ohne Einkaufswunsch lässt die Liste leer', () {
    final butter = _item('Butter', 1, 'Packung');
    pantry.save(butter);
    pantry.consume(butter, 2);
    expect(pantry.getItems(), isEmpty);
    expect(shopping.getItems(), isEmpty);
  });

  test('ungültige Menge und fehlender Eintrag ändern nichts', () {
    final flour = _item('Mehl', 500, 'g');
    pantry.save(flour);
    expect(() => pantry.consume(flour, 0), throwsArgumentError);
    expect(() => pantry.consume(flour, double.nan), throwsArgumentError);
    expect(
      () => pantry.consume(_item('Gibt es nicht', 1, 'g'), 1),
      throwsStateError,
    );
    expect(pantry.getItems().single.quantity, 500);
  });

  test('Speicher ohne initialize meldet einen verständlichen Fehler', () {
    expect(
      () => PantryStorage(opener: temp.opener).getItems(),
      throwsStateError,
    );
  });
}
