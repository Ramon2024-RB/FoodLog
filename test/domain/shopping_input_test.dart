import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/domain/shopping_input.dart';

// Dieselben Beispiele prüft ios/RunnerTests/RunnerTests.swift für den
// Siri-Kurzbefehl. Bei Änderungen beide Dateien anpassen.
void main() {
  group('getippte Eingabe', () {
    test('Menge und Einheit vor dem Namen', () {
      expect(ShoppingInput.parse('2 l Milch'), (
        name: 'Milch',
        quantity: 2,
        unit: 'l',
      ));
      expect(ShoppingInput.parse('250g Butter'), (
        name: 'Butter',
        quantity: 250,
        unit: 'g',
      ));
    });

    test('ohne Zahl ohne Mengenangabe, Text bleibt unverändert', () {
      expect(ShoppingInput.parse('Milch und Eier'), (
        name: 'Milch und Eier',
        quantity: 0,
        unit: 'Stück',
      ));
    });
  });

  group('Aufteilen gesprochener Sätze', () {
    test('Komma und „und“', () {
      expect(ShoppingInput.split('Milch, 2 Eier und Tomaten'), [
        'Milch',
        '2 Eier',
        'Tomaten',
      ]);
    });

    test('Semikolon, Zeilenumbruch, „&“ und „sowie“', () {
      expect(ShoppingInput.split('Milch; Butter\nKäse & Brot sowie Salz'), [
        'Milch',
        'Butter',
        'Käse',
        'Brot',
        'Salz',
      ]);
    });

    test('Dezimalkomma trennt nicht', () {
      expect(ShoppingInput.split('1,5 kg Mehl, Zucker'), [
        '1,5 kg Mehl',
        'Zucker',
      ]);
    });

    test('Satzzeichen am Ende und Füllwörter am Anfang entfallen', () {
      expect(
        ShoppingInput.split('Bitte noch Brot, etwas Petersilie und Eier.'),
        ['Brot', 'Petersilie', 'Eier'],
      );
      expect(ShoppingInput.split('ein paar Äpfel!'), ['Äpfel']);
    });

    test('„und“ nur als eigenes Wort', () {
      expect(ShoppingInput.split('Mundwasser und Hundefutter'), [
        'Mundwasser',
        'Hundefutter',
      ]);
    });

    test('leere Eingaben ergeben keine Artikel', () {
      expect(ShoppingInput.split(''), isEmpty);
      expect(ShoppingInput.split(' , und ; . '), isEmpty);
    });
  });

  group('Artikel aus gesprochenen Sätzen', () {
    test('Mengen, Einheiten und Namen', () {
      expect(ShoppingInput.parseSpoken('Milch, 2 Eier und 1,5 kg Mehl'), [
        (name: 'Milch', quantity: 0, unit: 'Stück'),
        (name: 'Eier', quantity: 2, unit: 'Stück'),
        (name: 'Mehl', quantity: 1.5, unit: 'kg'),
      ]);
    });

    test('Zahlwörter werden zu Mengen', () {
      expect(ShoppingInput.parseSpoken('zwei Liter Milch und eine Gurke'), [
        (name: 'Milch', quantity: 2, unit: 'l'),
        (name: 'Gurke', quantity: 1, unit: 'Stück'),
      ]);
      expect(ShoppingInput.parseSpoken('eineinhalb Kilo Kartoffeln'), [
        (name: 'Kartoffeln', quantity: 1.5, unit: 'kg'),
      ]);
      expect(ShoppingInput.parseSpoken('Fünf Packungen Nudeln'), [
        (name: 'Nudeln', quantity: 5, unit: 'Packung'),
      ]);
    });

    test('ein einzelnes Zahlwort bleibt ein Name', () {
      expect(ShoppingInput.parseSpoken('Eins'), [
        (name: 'Eins', quantity: 0, unit: 'Stück'),
      ]);
    });

    test('Name beginnt mit Großbuchstaben', () {
      expect(ShoppingInput.parseSpoken('milch und 3 äpfel'), [
        (name: 'Milch', quantity: 0, unit: 'Stück'),
        (name: 'Äpfel', quantity: 3, unit: 'Stück'),
      ]);
    });

    test('Spanne zählt mit der größeren Menge', () {
      expect(ShoppingInput.parseSpoken('2-3 Zwiebeln'), [
        (name: 'Zwiebeln', quantity: 3, unit: 'Stück'),
      ]);
    });

    test(
      'gesprochene Mengen: halb, Pfund, Dutzend, Spanne mit Zahlwörtern',
      () {
        expect(ShoppingInput.parseSpoken('ein halbes Kilo Mehl'), [
          (name: 'Mehl', quantity: 0.5, unit: 'kg'),
        ]);
        expect(ShoppingInput.parseSpoken('einen halben Liter Milch'), [
          (name: 'Milch', quantity: 0.5, unit: 'l'),
        ]);
        expect(ShoppingInput.parseSpoken('ein Pfund Hackfleisch'), [
          (name: 'Hackfleisch', quantity: 500, unit: 'g'),
        ]);
        expect(ShoppingInput.parseSpoken('ein Dutzend Eier'), [
          (name: 'Eier', quantity: 12, unit: 'Stück'),
        ]);
        expect(ShoppingInput.parseSpoken('zwei bis drei Zwiebeln'), [
          (name: 'Zwiebeln', quantity: 3, unit: 'Stück'),
        ]);
      },
    );

    test('Spanne ab 0, Tausenderpunkt und Obergrenze wie in Swift', () {
      expect(ShoppingInput.parseSpoken('0-2 Eier'), [
        (name: 'Eier', quantity: 2, unit: 'Stück'),
      ]);
      expect(ShoppingInput.parseSpoken('1.000 g Mehl'), [
        (name: 'Mehl', quantity: 1000, unit: 'g'),
      ]);
      expect(ShoppingInput.parseSpoken('1.5 kg Mehl'), [
        (name: 'Mehl', quantity: 1.5, unit: 'kg'),
      ]);
      expect(ShoppingInput.parseSpoken('200000 g Mehl'), [
        (name: '200000 g Mehl', quantity: 0, unit: 'Stück'),
      ]);
    });

    test('Zeilenumbrüche mit \\r und zerlegte Umlaute', () {
      expect(ShoppingInput.split('Milch\r\nButter\rKäse'), [
        'Milch',
        'Butter',
        'Käse',
      ]);
      // „fünf“ mit zerlegtem „ü“ (u + U+0308)
      expect(ShoppingInput.parseSpoken('fu\u0308nf A\u0308pfel'), [
        (name: 'Äpfel', quantity: 5, unit: 'Stück'),
      ]);
    });
  });
}
