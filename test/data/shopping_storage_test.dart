import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/shopping_item.dart';
import 'package:foodlog/data/pantry_storage.dart';
import 'package:foodlog/data/shopping_storage.dart';
import 'package:foodlog/domain/departments.dart';
import 'package:foodlog/domain/shelf_life.dart';

import '../support/fixtures.dart';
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
    // Summiert in der Grundeinheit; angezeigt wird „1,5 l“.
    expect(items.single.quantity, 1500);
    expect(items.single.unit, 'ml');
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
      () => storage.add(name: 'Mehl', quantity: -1, unit: 'g'),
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

  test('Synonyme und Plural werden zusammengeführt und summiert', () {
    storage.add(name: 'Zwiebeln', quantity: 2, unit: 'Stück');
    storage.add(name: 'Zwiebel', quantity: 160, unit: 'g');
    storage.add(name: 'Schlagsahne', quantity: 200, unit: 'ml');
    storage.add(name: 'Sahne', quantity: 0.25, unit: 'l');
    storage.add(name: 'Mehl', quantity: 1, unit: 'kg');
    storage.add(name: 'Weizenmehl', quantity: 500, unit: 'g');
    final byName = {
      for (final item in storage.getItems())
        item.name: (item.quantity, item.unit),
    };
    expect(byName, {
      'Zwiebeln': (4.0, 'Stück'),
      'Schlagsahne': (450.0, 'ml'),
      'Mehl': (1500.0, 'g'),
    });
  });

  test('Artikel ohne Menge bekommen beim Zusammenführen eine Menge', () {
    storage.add(name: 'Milch', quantity: 0, unit: '');
    expect(storage.getItems().single.hasQuantity, isFalse);
    storage.add(name: 'Milch', quantity: 0, unit: '');
    storage.add(name: 'Milch', quantity: 1, unit: 'l');
    final milk = storage.getItems().single;
    expect(milk.quantity, 1000);
    expect(milk.unit, 'ml');
  });

  test('Abteilung: Stichwort, Änderung wird gemerkt', () {
    storage.add(name: 'Tomaten', quantity: 3, unit: 'Stück');
    storage.add(name: 'Xylit', quantity: 1, unit: 'Packung');
    var items = {for (final i in storage.getItems()) i.name: i};
    expect(items['Tomaten']!.department, Department.produce);
    expect(items['Xylit']!.department, Department.other);

    storage.setDepartment(items['Xylit']!, Department.spicesBaking);
    expect(storage.suggestDepartment('Xylit'), Department.spicesBaking);
    storage.delete(items['Xylit']!.id);
    storage.add(name: 'Xylit', quantity: 1, unit: 'Packung');
    items = {for (final i in storage.getItems()) i.name: i};
    expect(items['Xylit']!.department, Department.spicesBaking);
  });

  test('ensureAtLeast vergleicht umgerechnete Mengen', () {
    storage.add(name: 'Mehl', quantity: 1, unit: 'kg');
    final result = storage.ensureAtLeast([
      ShoppingNeed(
        name: 'Weizenmehl',
        quantity: 500,
        unit: 'g',
        placeholder: false,
      ),
    ]);
    expect(result.unchanged, 1);
    expect(storage.getItems().single.quantity, 1000);
  });

  test('addAll addiert zu offenen Artikeln statt sie zu verdoppeln', () {
    storage.add(name: 'Mehl', quantity: 1, unit: 'kg');
    storage.add(name: 'Milch', quantity: 0.5, unit: 'l');
    storage.add(name: 'Petersilie', quantity: 0, unit: 'Stück');
    storage.add(name: 'Eier', quantity: 6, unit: 'Stück');
    storage.setCompleted(
      storage.getItems().firstWhere((item) => item.name == 'Eier').id,
      true,
    );
    storage.addAll([
      ShoppingNeed(name: 'Mehl', quantity: 500, unit: 'g', placeholder: false),
      ShoppingNeed(
        name: 'Milch',
        quantity: 250,
        unit: 'ml',
        placeholder: false,
      ),
      ShoppingNeed(
        name: 'Petersilie',
        quantity: 0,
        unit: 'Stück',
        placeholder: true,
      ),
      ShoppingNeed(
        name: 'Eier',
        quantity: 2,
        unit: 'Stück',
        placeholder: false,
      ),
      ShoppingNeed(name: 'Salz', quantity: 0, unit: 'Stück', placeholder: true),
    ]);
    final open = storage.getItems().where((item) => !item.completed).toList();
    final byName = {for (final item in open) item.name: item};
    // Je Artikel nur ein offener Eintrag; Mengen in der Grundeinheit summiert.
    expect(open, hasLength(5));
    expect(byName['Mehl']!.quantity, 1500);
    expect(byName['Mehl']!.unit, 'g');
    expect(byName['Milch']!.quantity, 750);
    expect(byName['Petersilie']!.hasQuantity, isFalse);
    // Erledigte Eier werden nicht aufgefüllt, sondern neu angelegt.
    expect(byName['Eier']!.quantity, 2);
    expect(byName['Salz']!.hasQuantity, isFalse);
  });

  test('addAll ergänzt einen Artikel ohne Menge um die Menge', () {
    storage.add(name: 'Zwiebeln', quantity: 0, unit: 'Stück');
    storage.addAll([
      ShoppingNeed(
        name: 'Zwiebel',
        quantity: 2,
        unit: 'Stück',
        placeholder: false,
      ),
    ]);
    final item = storage.getItems().single;
    expect(item.quantity, 2);
  });

  group('Gekauftes in den Vorrat übernehmen', () {
    late PantryStorage pantry;

    setUp(() async {
      pantry = PantryStorage(opener: temp.opener);
      await pantry.initialize();
    });

    void check(String name) {
      final item = storage.getItems().firstWhere((i) => i.name == name);
      storage.setCompleted(item.id, true);
    }

    test('nur abgehakte Artikel, mit Datum für Frisches', () {
      storage.add(name: 'Hackfleisch', quantity: 500, unit: 'g');
      storage.add(name: 'Nudeln', quantity: 500, unit: 'g');
      storage.add(name: 'Brot', quantity: 1, unit: 'Stück');
      check('Hackfleisch');
      check('Nudeln');
      final meat = storage.getItems().firstWhere(
        (i) => i.name == 'Hackfleisch',
      );

      final transfer = storage.transferCompletedToPantry(
        dates: {meat.id: PurchaseDate(DateKind.useBy, DateTime(2026, 12, 12))},
      );

      expect(transfer.count, 2);
      expect(storage.getItems().single.name, 'Brot');
      final items = {for (final i in pantry.getItems()) i.name: i};
      expect(items['Hackfleisch']!.dateKind, DateKind.useBy);
      expect(items['Hackfleisch']!.expiryDate, DateTime(2026, 12, 12));
      expect(items['Hackfleisch']!.location, 'Kühlschrank');
      expect(items['Hackfleisch']!.restockQuantity, 500);
      expect(items['Nudeln']!.dateKind, DateKind.none);
      expect(items['Nudeln']!.department, Department.pantry);
    });

    test('Grundvorrat wird aufgefüllt statt neu angelegt', () {
      pantry.save(pantryItem('Salz', 0, 'g', staple: true, restock: 500));
      storage.add(name: 'Salz', quantity: 1, unit: 'kg');
      check('Salz');
      storage.transferCompletedToPantry();
      final salt = pantry.getItems().single;
      expect(salt.quantity, 1000);
      expect(salt.staple, isTrue);
    });

    test('Auffüllen des Grundvorrats setzt das alte MHD zurück', () {
      pantry.save(
        pantryItem(
          'Mehl',
          100,
          'g',
          staple: true,
          dateKind: DateKind.bestBefore,
          date: DateTime(2026, 1, 1),
        ),
      );
      storage.add(name: 'Mehl', quantity: 1, unit: 'kg');
      check('Mehl');
      storage.transferCompletedToPantry();
      final flour = pantry.getItems().single;
      expect(flour.quantity, 1100);
      expect(flour.expiryDate, isNull);
    });

    test('Auffüllen mit abgefragtem Datum übernimmt das neue Datum', () {
      pantry.save(
        pantryItem(
          'Joghurt',
          1,
          'Stück',
          staple: true,
          dateKind: DateKind.useBy,
          date: DateTime(2026, 1, 1),
        ),
      );
      storage.add(name: 'Joghurt', quantity: 2, unit: 'Stück');
      check('Joghurt');
      final item = storage.getItems().single;
      storage.transferCompletedToPantry(
        dates: {item.id: PurchaseDate(DateKind.useBy, DateTime(2026, 12, 20))},
      );
      expect(pantry.getItems().single.expiryDate, DateTime(2026, 12, 20));
    });

    test('gleiche Ware mit Datum bleibt ein eigener Eintrag', () {
      pantry.save(
        pantryItem(
          'Milch',
          1,
          'l',
          dateKind: DateKind.bestBefore,
          date: DateTime(2026, 12, 11),
        ),
      );
      storage.add(name: 'Milch', quantity: 1, unit: 'l');
      check('Milch');
      final milk = storage.getItems().single;
      storage.transferCompletedToPantry(
        dates: {
          milk.id: PurchaseDate(DateKind.bestBefore, DateTime(2026, 12, 20)),
        },
      );
      expect(pantry.getItems(), hasLength(2));
    });

    test('Artikel ohne Datum füllen gleichnamigen Vorrat ohne Datum auf', () {
      pantry.save(pantryItem('Reis', 500, 'g'));
      storage.add(name: 'Reis', quantity: 1, unit: 'kg');
      check('Reis');
      storage.transferCompletedToPantry();
      expect(pantry.getItems().single.quantity, 1500);
    });

    test('Rückgängig entfernt neue Einträge, setzt aufgefüllte zurück und '
        'stellt die Liste wieder her', () {
      final flour = pantryItem(
        'Mehl',
        100,
        'g',
        staple: true,
        dateKind: DateKind.bestBefore,
        date: DateTime(2026, 1, 1),
      );
      pantry.save(flour);
      // Zwei erledigte Mehl-Artikel füllen denselben Vorratseintrag auf.
      storage.add(name: 'Mehl', quantity: 500, unit: 'g');
      check('Mehl');
      storage.add(name: 'Mehl', quantity: 1, unit: 'kg');
      storage.add(name: 'Nudeln', quantity: 500, unit: 'g');
      storage.add(name: 'Brot', quantity: 1, unit: 'Stück');
      for (final item in storage.getItems()) {
        if (item.name != 'Brot') storage.setCompleted(item.id, true);
      }
      final before = storage.getItems();

      final transfer = storage.transferCompletedToPantry();
      expect(transfer.count, 3);
      expect(pantry.getItems(), hasLength(2));
      expect(
        pantry.getItems().firstWhere((i) => i.name == 'Mehl').quantity,
        1600,
      );

      storage.undoTransfer(transfer);
      final restoredFlour = pantry.getItems().single;
      expect(restoredFlour.id, flour.id);
      expect(restoredFlour.quantity, 100);
      expect(restoredFlour.expiryDate, DateTime(2026, 1, 1));
      final items = storage.getItems();
      expect(
        {for (final i in items) i.id: i.completed},
        {for (final i in before) i.id: i.completed},
      );
    });
  });
}
