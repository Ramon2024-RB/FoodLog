import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/domain/quantity.dart';

void main() {
  group('parseNumber', () {
    test('erkennt ganze Zahlen und Dezimalzahlen mit Komma oder Punkt', () {
      expect(Quantities.parseNumber('3'), 3);
      expect(Quantities.parseNumber('1,5'), 1.5);
      expect(Quantities.parseNumber('0.25'), 0.25);
    });

    test('erkennt Brüche und gemischte Brüche', () {
      expect(Quantities.parseNumber('1/2'), 0.5);
      expect(Quantities.parseNumber('3 / 4'), 0.75);
      expect(Quantities.parseNumber('1 1/2'), 1.5);
      expect(Quantities.parseNumber('2⁄3'), closeTo(2 / 3, 1e-9));
    });

    test('erkennt Unicode-Brüche, auch mit ganzer Zahl davor', () {
      expect(Quantities.parseNumber('½'), 0.5);
      expect(Quantities.parseNumber('¾'), 0.75);
      expect(Quantities.parseNumber('⅓'), closeTo(1 / 3, 1e-9));
      expect(Quantities.parseNumber('1½'), 1.5);
      expect(Quantities.parseNumber('2 ¼'), 2.25);
    });

    test('lehnt Unsinn und Division durch null ab', () {
      expect(Quantities.parseNumber('abc'), isNull);
      expect(Quantities.parseNumber('1/0'), isNull);
      expect(Quantities.parseNumber(''), isNull);
    });
  });

  group('parseAmount', () {
    test('erkennt Spannen mit Bindestrich und Gedankenstrich', () {
      final hyphen = Quantities.parseAmount('1-2')!;
      expect(hyphen.value, 1);
      expect(hyphen.upper, 2);
      final dash = Quantities.parseAmount('1 – 2')!;
      expect(dash.value, 1);
      expect(dash.upper, 2);
      expect(dash.maximum, 2);
    });

    test('lehnt absteigende Spannen ab', () {
      expect(Quantities.parseAmount('3-1'), isNull);
    });
  });

  group('parseLine', () {
    test('zerlegt Menge, Einheit und Zutat', () {
      final line = Quantities.parseLine('250 g Mehl');
      expect(line.amount!.value, 250);
      expect(line.amountText, '250');
      expect(line.unit, 'g');
      expect(line.name, 'Mehl');
    });

    test('erkennt Einheit direkt an der Zahl', () {
      final line = Quantities.parseLine('250g Zucker');
      expect(line.unit, 'g');
      expect(line.name, 'Zucker');
    });

    test('vereinheitlicht Einheiten-Schreibweisen', () {
      expect(Quantities.parseLine('2 EL. Öl').unit, 'EL');
      expect(Quantities.parseLine('1 Messerspitze Muskat').unit, 'Msp.');
      expect(Quantities.parseLine('3 Zehen Knoblauch').unit, 'Zehe');
      expect(Quantities.parseLine('1 Pck. Backpulver').unit, 'Packung');
    });

    test('behält den Mengentext für den Editor bei', () {
      expect(Quantities.parseLine('1 1/2 TL Salz').amountText, '1 1/2');
      expect(Quantities.parseLine('½ Bund Petersilie').amountText, '½');
      expect(Quantities.parseLine('1-2 Zwiebeln').amountText, '1-2');
    });

    test('Zahl ohne Einheit: Rest ist die Zutat', () {
      final line = Quantities.parseLine('2 Eier');
      expect(line.unit, isNull);
      expect(line.name, 'Eier');
    });

    test('nur Einheit ohne Zutat wird als Zutat gelesen', () {
      final line = Quantities.parseLine('2 Dosen');
      expect(line.unit, isNull);
      expect(line.name, 'Dosen');
    });

    test('Zeilen ohne Menge bleiben vollständig als Zutat erhalten', () {
      final line = Quantities.parseLine('Salz und Pfeffer');
      expect(line.amount, isNull);
      expect(line.amountText, '');
      expect(line.name, 'Salz und Pfeffer');
    });
  });

  group('scaleIngredient', () {
    test('Regression: 1/2 TL wird verdoppelt zu 1 TL, nicht zu 2/2 TL', () {
      expect(Quantities.scaleIngredient('1/2 TL Salz', 2, 4), '1 TL Salz');
    });

    test('gleiche Portionszahl lässt die Zeile unverändert', () {
      expect(Quantities.scaleIngredient('1/2 TL Salz', 2, 2), '1/2 TL Salz');
    });

    test('gemischte und Unicode-Brüche werden skaliert', () {
      expect(Quantities.scaleIngredient('1 1/2 EL Öl', 2, 4), '3 EL Öl');
      expect(Quantities.scaleIngredient('½ Zwiebel', 1, 3), '1,5 Zwiebel');
    });

    test('Spannen werden an beiden Grenzen skaliert', () {
      expect(Quantities.scaleIngredient('1-2 Zwiebeln', 2, 4), '2–4 Zwiebeln');
      expect(Quantities.scaleIngredient('1–2 Zwiebeln', 2, 2), '1–2 Zwiebeln');
    });

    test('Prise, Messerspitze und „nach Geschmack" werden nicht skaliert', () {
      expect(Quantities.scaleIngredient('1 Prise Salz', 2, 6), '1 Prise Salz');
      expect(
        Quantities.scaleIngredient('1 Msp. Muskat', 2, 6),
        '1 Msp. Muskat',
      );
      expect(
        Quantities.scaleIngredient('1 TL Pfeffer nach Geschmack', 2, 6),
        '1 TL Pfeffer nach Geschmack',
      );
      expect(Quantities.scaleIngredient('Salz', 2, 6), 'Salz');
    });

    test('ab 1000 g bzw. ml wird in kg bzw. l angezeigt', () {
      expect(Quantities.scaleIngredient('500 g Mehl', 2, 6), '1,5 kg Mehl');
      expect(Quantities.scaleIngredient('400 ml Milch', 2, 5), '1 l Milch');
    });

    test('unter 1000 g wird aus kg wieder g', () {
      expect(
        Quantities.scaleIngredient('1 kg Kartoffeln', 4, 1),
        '250 g Kartoffeln',
      );
    });

    test('Ergebnis wird mit Komma angezeigt', () {
      expect(Quantities.scaleIngredient('1 Ei', 2, 3), '1,5 Ei');
    });
  });

  group('roundForKitchen', () {
    test('g und ml ganzzahlig, unter 10 auf 0,5', () {
      expect(Quantities.roundForKitchen(123.4, 'g').value, 123);
      expect(Quantities.roundForKitchen(7.3, 'g').value, 7.5);
      expect(Quantities.roundForKitchen(0.3, 'ml').value, 0.5);
    });

    test('kg mit höchstens zwei Nachkommastellen', () {
      final result = Quantities.roundForKitchen(1234, 'g');
      expect(result.unit, 'kg');
      expect(result.value, 1.23);
    });

    test('Stück auf halbe Einheiten, nie 0', () {
      expect(Quantities.roundForKitchen(1.3, 'Stück').value, 1.5);
      expect(Quantities.roundForKitchen(1.2, 'Stück').value, 1);
      expect(Quantities.roundForKitchen(0.1, 'Stück').value, 0.5);
      expect(Quantities.roundForKitchen(2.6, null).value, 2.5);
    });

    test('Löffel unter 1 auf Viertel', () {
      expect(Quantities.roundForKitchen(0.3, 'TL').value, 0.25);
      expect(Quantities.roundForKitchen(1.3, 'EL').value, 1.5);
    });

    test('kleine Mengen werden nicht auf mehr als das Doppelte erhöht', () {
      // 0,1 TL würde sonst zu ¼ TL.
      expect(Quantities.roundForKitchen(0.1, 'TL').value, 0.1);
      expect(Quantities.roundForKitchen(0.15, 'TL').value, 0.25);
      expect(Quantities.roundForKitchen(0.1, 'ml').value, 0.1);
      // Ein halbes Stück bleibt die kleinste Stückmenge.
      expect(Quantities.roundForKitchen(0.1, 'Stück').value, 0.5);
    });

    test('Milligramm werden nicht auf 0,5 g aufgerundet', () {
      expect(Quantities.scaleIngredient('3 mg Safran', 1, 2), '6 mg Safran');
      final result = Quantities.roundForKitchen(0.2, 'g');
      expect(result.unit, 'mg');
      expect(result.value, 200);
      expect(Quantities.roundForKitchen(0.5, 'g').unit, 'g');
    });
  });

  group('Tausenderpunkt und Obergrenze', () {
    test('Punkt mit genau drei Ziffern trennt Tausender', () {
      expect(Quantities.parseNumber('1.000'), 1000);
      expect(Quantities.parseNumber('1.000,5'), 1000.5);
      expect(Quantities.parseNumber('1.5'), 1.5);
      expect(Quantities.parseNumber('1.0005'), 1.0005);
      expect(Quantities.parseLine('1.000 g Mehl').amount!.value, 1000);
      expect(Quantities.parseLine('1.5 kg Mehl').amount!.value, 1.5);
    });

    test('riesige Zahlen stürzen nicht ab und gelten nicht als Menge', () {
      final huge = '9' * 400;
      expect(Quantities.parseNumber(huge), isNull);
      expect(Quantities.parseLine('$huge g Mehl').amount, isNull);
      expect(Quantities.parseLine('200000 g Mehl').amount, isNull);
      expect(Quantities.formatStored(double.infinity, 'g'), '');
      expect(Quantities.formatStored(1e300, 'g'), isNotEmpty);
      expect(Quantities.formatNumber(double.nan), '–');
      expect(Quantities.isValidQuantity(100000), isTrue);
      expect(Quantities.isValidQuantity(100001), isFalse);
    });

    test('Spanne ab 0 zählt mit der größeren Menge', () {
      expect(Quantities.parseLine('0-2 Eier').amount!.maximum, 2);
    });
  });

  group('formatNumber', () {
    test('ganze Zahlen ohne Nachkommastellen, sonst mit Komma', () {
      expect(Quantities.formatNumber(2), '2');
      expect(Quantities.formatNumber(2.5), '2,5');
      expect(Quantities.formatNumber(0.333333), '0,33');
      expect(Quantities.formatNumber(1.999), '2');
    });
  });

  group('VoiceOver', () {
    test('Einheiten werden ausgeschrieben', () {
      expect(Quantities.spokenStored(2, 'l'), '2 Liter');
      expect(Quantities.spokenStored(500, 'g'), '500 Gramm');
      expect(Quantities.spokenStored(1, 'Packung'), '1 Packung');
      expect(Quantities.spokenStored(3, 'Packung'), '3 Packungen');
      expect(Quantities.spokenStored(1.5, 'EL'), '1,5 Esslöffel');
      expect(Quantities.spokenStored(0, 'g'), '');
    });
  });
}
