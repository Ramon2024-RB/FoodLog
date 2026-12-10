import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/domain/ingredient_names.dart';

void expectSame(String a, String b) => expect(
  IngredientNames.key(a),
  IngredientNames.key(b),
  reason: '„$a“ und „$b“ sollten gleich sein',
);

void main() {
  group('Synonyme', () {
    test('Hackfleisch in allen Schreibweisen', () {
      for (final name in [
        'Hack',
        'Faschiertes',
        'Rinderhack',
        'gemischtes Hack',
        'Gemischtes Hackfleisch',
        'Hackfleisch, gemischt',
      ]) {
        expectSame(name, 'Hackfleisch');
      }
    });

    test('weitere Gruppen aus der Küchenpraxis', () {
      const pairs = [
        ('Schlagsahne', 'Sahne'),
        ('Porree', 'Lauch'),
        ('Paprikaschoten', 'Paprika'),
        ('Lauchzwiebeln', 'Frühlingszwiebel'),
        ('Pilze', 'Champignons'),
        ('Weizenmehl Type 405', 'Mehl'),
        ('Mehl Type 550', 'Mehl'),
        ('Eigelb', 'Ei'),
        ('Eiweiß', 'Eier'),
        ('Frischhefe', 'Hefe'),
        ('Trockenhefe', 'Hefe'),
        ('Olivenöl', 'Öl'),
        ('Rapsöl', 'Öl'),
        ('Möhren', 'Karotte'),
        ('Knoblauchzehen', 'Knoblauch'),
        ('Crème fraîche', 'Creme fraiche'),
      ];
      for (final (a, b) in pairs) {
        expectSame(a, b);
      }
    });

    test('verschiedene Zutaten bleiben verschieden', () {
      const pairs = [
        ('Puderzucker', 'Zucker'),
        ('Paprikapulver', 'Paprika'),
        ('Saure Sahne', 'Sahne'),
        ('Dinkelmehl', 'Mehl'),
        ('Passierte Tomaten', 'Tomaten'),
      ];
      for (final (a, b) in pairs) {
        expect(
          IngredientNames.key(a),
          isNot(IngredientNames.key(b)),
          reason: '„$a“ und „$b“ sind verschieden',
        );
      }
    });

    test('Paprika edelsüß ist Paprikapulver', () {
      expectSame('Paprika edelsüß', 'Paprikapulver');
    });
  });

  group('Plural', () {
    test('allgemeine Regeln für Singular und Plural', () {
      const pairs = [
        ('Tomaten', 'Tomate'),
        ('Zwiebeln', 'Zwiebel'),
        ('Kartoffeln', 'Kartoffel'),
        ('Champignons', 'Champignon'),
        ('Bohnen', 'Bohne'),
        ('Zitronen', 'Zitrone'),
        ('Äpfel', 'Apfel'),
        ('Walnüsse', 'Walnuss'),
        ('Erdbeeren', 'Erdbeere'),
      ];
      for (final (a, b) in pairs) {
        expectSame(a, b);
      }
    });
  });

  group('Eigenschaftswörter und Zusätze', () {
    test('werden auch mitten im Namen entfernt', () {
      expectSame('2 große rote Zwiebeln', 'Zwiebel');
      expectSame('weiche Butter', 'Butter');
      expectSame('kalte Butter', 'Butter');
      expectSame('zerlassene Butter', 'Butter');
      expectSame('Zwiebel, gewürfelt', 'Zwiebel');
      expectSame('Petersilie, gehackt', 'Petersilie');
      expectSame('frisch gehackte Petersilie', 'Petersilie');
      expectSame('Eier (Größe M)', 'Eier');
      expectSame('Eier Gr. M', 'Ei');
      expectSame('festkochende Kartoffeln', 'Kartoffel');
      expectSame('lauwarmes Wasser', 'Wasser');
    });

    test('Wendungen wie „nach Geschmack“ entfallen', () {
      expectSame('Salz nach Geschmack', 'Salz');
      expectSame('Pfeffer aus der Mühle', 'Pfeffer');
      expectSame('Öl zum Braten', 'Öl');
    });

    test('leere Eingabe ergibt leeren Schlüssel', () {
      expect(IngredientNames.key('  '), isEmpty);
      expect(IngredientNames.same('', ''), isFalse);
    });
  });
}
