import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/domain/conversions.dart';
import 'package:foodlog/domain/ingredient_names.dart';

double? convert(double value, String from, String to, String name) =>
    IngredientConversions.convert(value, from, to, IngredientNames.key(name));

void main() {
  test('Gewicht und Volumen werden direkt umgerechnet', () {
    expect(convert(1.5, 'kg', 'g', 'Mehl'), 1500);
    expect(convert(250, 'ml', 'l', 'Milch'), 0.25);
    expect(convert(1, 'EL', 'TL', 'Zimt'), 3);
  });

  test('Stück ↔ Gramm für häufige Zutaten', () {
    expect(convert(2, 'Stück', 'g', 'Eier'), 120);
    expect(convert(160, 'g', 'Stück', 'Zwiebeln'), 2);
    expect(convert(1, 'Stück', 'g', 'Eigelb'), 60);
    expect(convert(1, 'Stück', 'g', 'Unbekanntes'), isNull);
  });

  test('EL ↔ Gramm für trockene Zutaten', () {
    expect(convert(2, 'EL', 'g', 'Mehl'), 20);
    expect(convert(1, 'EL', 'g', 'Zucker'), 15);
    expect(convert(2, 'EL', 'g', 'weiche Butter'), 30);
    expect(convert(3, 'TL', 'g', 'Zucker'), 15);
    // Ohne Richtwert keine Umrechnung von Löffeln trockener Zutaten in ml.
    expect(convert(1, 'EL', 'ml', 'Mehl'), isNull);
  });

  test('Flüssigkeiten: 1 ml ≈ 1 g, Löffel über ml', () {
    expect(convert(200, 'ml', 'g', 'Sahne'), 200);
    expect(convert(0.5, 'kg', 'l', 'Milch'), 0.5);
    expect(convert(2, 'EL', 'ml', 'Olivenöl'), 30);
    expect(convert(100, 'ml', 'g', 'Mehl'), isNull);
  });

  test('Prise und unbekannte Zähleinheiten lassen sich nicht umrechnen', () {
    expect(convert(1, 'Prise', 'g', 'Salz'), isNull);
    expect(convert(1, 'Zehe', 'Stück', 'Knoblauch'), isNull);
    expect(convert(1, 'Packung', 'g', 'Butter'), isNull);
  });
}
