import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/shopping_item.dart';
import 'package:foodlog/data/shopping_storage.dart';

import '../support/temp_database.dart';

void main() {
  late TempDatabase temp;
  late ShoppingStorage storage;

  setUp(() async {
    temp = TempDatabase.create();
    storage = ShoppingStorage(opener: temp.opener);
    await storage.initialize();
  });

  tearDown(() => temp.dispose());

  test('gleicher Artikel mit gleicher Einheit wird zusammengeführt', () {
    storage.add(name: 'Milch', quantity: 1, unit: 'l');
    storage.add(name: ' milch ', quantity: 0.5, unit: 'l');
    final items = storage.getItems();
    expect(items, hasLength(1));
    expect(items.single.quantity, 1.5);
    expect(items.single.name, 'Milch');
  });

  test('unterschiedliche Schreibweisen derselben Einheit werden erkannt', () {
    storage.add(name: 'Eier', quantity: 6, unit: 'Stück');
    storage.add(name: 'Eier', quantity: 4, unit: 'Stk.');
    final items = storage.getItems();
    expect(items, hasLength(1));
    expect(items.single.quantity, 10);
    expect(items.single.unit, 'Stück');
  });

  test('verschiedene Einheiten bleiben getrennte Artikel', () {
    storage.add(name: 'Knoblauch', quantity: 1, unit: 'Stück');
    storage.add(name: 'Knoblauch', quantity: 2, unit: 'Zehe');
    expect(storage.getItems(), hasLength(2));
  });

  test('erledigte Artikel werden nicht wieder aufgefüllt', () {
    storage.add(name: 'Butter', quantity: 1, unit: 'Packung');
    final butter = storage.getItems().single;
    storage.setCompleted(butter.id, true);
    storage.add(name: 'Butter', quantity: 1, unit: 'Packung');
    final items = storage.getItems();
    expect(items, hasLength(2));
    expect(items.where((item) => item.completed), hasLength(1));
  });

  test('ungültige Artikel werden abgelehnt', () {
    expect(
      () => storage.add(name: '  ', quantity: 1, unit: 'g'),
      throwsArgumentError,
    );
    expect(
      () => storage.add(name: 'Mehl', quantity: 0, unit: 'g'),
      throwsArgumentError,
    );
  });

  test('ensureAtLeast erhöht nur auf die Mindestmenge, nie darunter', () {
    storage.add(name: 'Mehl', quantity: 200, unit: 'g');
    storage.add(name: 'Zucker', quantity: 500, unit: 'g');
    final result = storage.ensureAtLeast([
      ShoppingNeed(name: 'Mehl', quantity: 300, unit: 'g', placeholder: false),
      ShoppingNeed(
        name: 'zucker',
        quantity: 100,
        unit: 'g',
        placeholder: false,
      ),
      ShoppingNeed(
        name: 'Hefe',
        quantity: 1,
        unit: 'Packung',
        placeholder: false,
      ),
    ]);
    expect(result.added, 1);
    expect(result.raised, 1);
    expect(result.unchanged, 1);
    final byName = {
      for (final item in storage.getItems()) item.name: item.quantity,
    };
    expect(byName, {'Mehl': 300, 'Zucker': 500, 'Hefe': 1});
  });

  test('erledigte Artikel löschen lässt offene stehen', () {
    storage.add(name: 'Äpfel', quantity: 3, unit: 'Stück');
    storage.add(name: 'Birnen', quantity: 2, unit: 'Stück');
    final apples = storage.getItems().firstWhere((i) => i.name == 'Äpfel');
    storage.setCompleted(apples.id, true);
    storage.deleteCompleted();
    expect(storage.getItems().single.name, 'Birnen');
  });
}
