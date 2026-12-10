import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/domain/departments.dart';
import 'package:foodlog/domain/shelf_life.dart';

void main() {
  test('zehn Abteilungen in fester Reihenfolge', () {
    expect(Department.values.map((d) => d.label), [
      'Obst & Gemüse',
      'Brot & Backwaren',
      'Kühlregal',
      'Fleisch & Fisch',
      'Tiefkühl',
      'Vorratsschrank',
      'Gewürze & Backzutaten',
      'Getränke',
      'Drogerie & Haushalt',
      'Sonstiges',
    ]);
  });

  test('Vorschlag per Stichwortliste', () {
    const expected = {
      'Tomaten': Department.produce,
      'Rote Zwiebeln': Department.produce,
      'Vollkornbrot': Department.bakery,
      'Milch': Department.chilled,
      'Eier': Department.chilled,
      'Rinderhackfleisch': Department.meatFish,
      'TK-Erbsen': Department.frozen,
      'Spaghetti': Department.pantry,
      'Reis': Department.pantry,
      'Kokosmilch': Department.pantry,
      'Rapsöl': Department.pantry,
      'Paprikapulver': Department.spicesBaking,
      'Mehl': Department.spicesBaking,
      'Mineralwasser': Department.drinks,
      'Pfefferminztee': Department.pantry,
      'Spülmittel': Department.household,
      'Clementinen': Department.produce,
    };
    for (final entry in expected.entries) {
      expect(Departments.suggest(entry.key), entry.value, reason: entry.key);
    }
    expect(Departments.suggest('Xyz'), isNull);
    expect(Departments.suggest(''), isNull);
  });

  test('Schlüssel und Altkategorien', () {
    expect(Department.fromKey('chilled'), Department.chilled);
    expect(Department.fromKey('unbekannt'), Department.other);
    expect(Department.fromKey(null), Department.other);
    expect(
      Departments.fromLegacyCategory('Milchprodukte & Eier'),
      Department.chilled,
    );
    expect(Departments.fromLegacyCategory('Tiefkühlkost'), Department.frozen);
    expect(Departments.fromLegacyCategory('Sonstiges'), Department.other);
  });

  test('frische Abteilungen und Vorschläge für den Vorrat', () {
    expect(Department.meatFish.isFresh, isTrue);
    expect(Department.pantry.isFresh, isFalse);
    expect(Department.meatFish.suggestedDateKind, DateKind.useBy);
    expect(Department.chilled.suggestedDateKind, DateKind.bestBefore);
    expect(Department.frozen.suggestedLocation, 'Gefrierschrank');
  });
}
