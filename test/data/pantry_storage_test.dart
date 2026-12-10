import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/pantry_item.dart';
import 'package:foodlog/data/pantry_storage.dart';
import 'package:foodlog/data/shopping_storage.dart';

import '../support/temp_database.dart';

PantryItem _item(String name, double quantity, String unit) {
  final now = DateTime(2026, 11, 1);
  return PantryItem(
    id: 'id-$name',
    name: name,
    quantity: quantity,
    unit: unit,
    category: 'Sonstiges',
    location: 'Vorratsschrank',
    note: '',
    bestBefore: DateTime(2026, 12, 24),
    createdAt: now,
    updatedAt: now,
  );
}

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
    expect(loaded.bestBefore, DateTime(2026, 12, 24));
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
    pantry.consume(eggs, 4, toShoppingList: true);
    expect(pantry.getItems(), isEmpty);
    final need = shopping.getItems().single;
    expect(need.name, 'Eier');
    expect(need.quantity, 4);
    expect(need.unit, 'Stück');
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
