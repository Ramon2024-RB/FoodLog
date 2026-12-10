import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/domain/units.dart';

void main() {
  test('Auswahlliste enthält alle gemeinsamen Einheiten', () {
    expect(Units.all, [
      'g',
      'kg',
      'ml',
      'l',
      'EL',
      'TL',
      'Prise',
      'Msp.',
      'Stück',
      'Zehe',
      'Bund',
      'Becher',
      'Dose',
      'Glas',
      'Packung',
      'Flasche',
      'Beutel',
      'Scheibe',
    ]);
  });

  test('jede Einheit der Liste ist auf sich selbst normalisiert', () {
    for (final unit in Units.all) {
      expect(Units.normalize(unit), unit, reason: unit);
    }
  });

  test('übliche Schreibweisen werden vereinheitlicht', () {
    expect(Units.normalize('Stk.'), 'Stück');
    expect(Units.normalize('Stueck'), 'Stück');
    expect(Units.normalize('Päckchen'), 'Packung');
    expect(Units.normalize('Gramm'), 'g');
    expect(Units.normalize('Liter'), 'l');
    expect(Units.normalize('Teelöffel'), 'TL');
    expect(Units.normalize('Scheiben'), 'Scheibe');
    expect(Units.normalize('Handvoll'), isNull);
  });

  test('Zehe bleibt getrennt von Knolle und Stück', () {
    expect(Units.normalize('Zehen'), 'Zehe');
    expect(Units.normalize('Knolle'), 'Stück');
    expect(Units.toBase(2, 'Zehe')!.unit, 'Zehe');
    expect(Units.toBase(1, 'Knolle')!.unit, 'Stück');
  });

  test('Umrechnung in Basiseinheiten', () {
    expect(Units.toBase(1.5, 'kg')!.value, 1500);
    expect(Units.toBase(2, 'EL')!.value, 30);
    expect(Units.toBase(1, 'TL')!.unit, 'ml');
    expect(Units.toBase(0.5, 'l')!.value, 500);
    expect(Units.toBase(1, 'Prise'), isNull);
    expect(Units.toBase(1, 'Msp.'), isNull);
  });

  test('bestehende, unbekannte Einheiten bleiben im Formular auswählbar', () {
    expect(Units.choicesFor('Stück'), Units.all);
    expect(Units.choicesFor('Kiste'), [...Units.all, 'Kiste']);
    expect(Units.selectionFor('Stk'), 'Stück');
    expect(Units.selectionFor('Kiste'), 'Kiste');
    expect(Units.selectionFor(null), 'Stück');
  });
}
