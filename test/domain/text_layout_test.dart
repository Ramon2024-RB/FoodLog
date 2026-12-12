import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/domain/recipe_text_parser.dart';
import 'package:foodlog/domain/text_layout.dart';

/// Zeile mit Lage in Anteilen der Bildgröße, Ursprung oben links.
RecognizedLine _line(
  String text,
  double left,
  double top, {
  double width = 0.3,
  double height = 0.025,
}) => RecognizedLine(text, left: left, top: top, width: width, height: height);

void main() {
  group('RecognizedLine.fromMap', () {
    test('liest die Werte des Kanals', () {
      final line = RecognizedLine.fromMap({
        'text': '200 g Mehl',
        'x': 0.1,
        'y': 0.2,
        'width': 0.3,
        'height': 0.04,
      });
      expect(line.text, '200 g Mehl');
      expect(line.left, 0.1);
      expect(line.top, 0.2);
      expect(line.bottom, closeTo(0.24, 1e-9));
    });

    test('fehlende oder ungültige Werte werden 0 bzw. begrenzt', () {
      final line = RecognizedLine.fromMap({
        'text': null,
        'x': double.nan,
        'y': 2,
        'width': -1,
      });
      expect(line.text, '');
      expect(line.left, 0);
      expect(line.top, 1);
      expect(line.width, 0);
      expect(line.height, 0);
    });
  });

  group('TextLayout.order', () {
    test('einspaltig: von oben nach unten, unabhängig von der Eingabe', () {
      final lines = [
        _line('2 Eier', 0.1, 0.285),
        _line('Pfannkuchen', 0.1, 0.10, width: 0.5, height: 0.04),
        _line('250 g Mehl', 0.1, 0.25),
        _line('500 ml Milch', 0.1, 0.32),
      ];
      expect(TextLayout.order(lines), [
        'Pfannkuchen',
        '',
        '250 g Mehl',
        '2 Eier',
        '500 ml Milch',
      ]);
    });

    test('zweispaltige Kochbuchseite: Titel, linke Spalte, rechte Spalte', () {
      // Absichtlich durcheinander, wie Vision die Zeilen liefern kann.
      final lines = [
        _line('Zubereitung', 0.55, 0.15, width: 0.2),
        _line('400 ml Kokosmilch', 0.08, 0.28),
        _line('1. Zwiebel würfeln und in', 0.55, 0.19, width: 0.38),
        _line('Linsen-Dal mit Spinat', 0.1, 0.05, width: 0.8, height: 0.04),
        _line('Zutaten', 0.08, 0.15, width: 0.15),
        _line('etwas Öl anbraten.', 0.55, 0.22, width: 0.25),
        _line('200 g rote Linsen', 0.08, 0.19),
        _line('2. Linsen und Kokosmilch', 0.55, 0.25, width: 0.38),
        _line('1 Zwiebel', 0.08, 0.22, width: 0.15),
        _line('zugeben, 20 Min. köcheln.', 0.55, 0.28, width: 0.38),
        _line('2 EL Currypaste', 0.08, 0.25),
      ];
      expect(TextLayout.order(lines), [
        'Linsen-Dal mit Spinat',
        '',
        'Zutaten',
        '200 g rote Linsen',
        '1 Zwiebel',
        '2 EL Currypaste',
        '400 ml Kokosmilch',
        '',
        'Zubereitung',
        '1. Zwiebel würfeln und in',
        'etwas Öl anbraten.',
        '2. Linsen und Kokosmilch',
        'zugeben, 20 Min. köcheln.',
      ]);
    });

    test('zweispaltige Seite ergibt ein vollständiges Rezept', () {
      final lines = [
        _line('Linsen-Dal', 0.1, 0.05, width: 0.8, height: 0.04),
        _line('Zutaten', 0.08, 0.15, width: 0.15),
        _line('200 g rote Linsen', 0.08, 0.19),
        _line('1 Zwiebel', 0.08, 0.22, width: 0.15),
        _line('400 ml Kokosmilch', 0.08, 0.25),
        _line('Zubereitung', 0.55, 0.15, width: 0.2),
        _line('1. Zwiebel würfeln und in', 0.55, 0.19, width: 0.38),
        _line('etwas Öl anbraten.', 0.55, 0.22, width: 0.25),
        _line('2. Linsen und Kokosmilch', 0.55, 0.25, width: 0.38),
        _line('zugeben, 20 Min. köcheln.', 0.55, 0.28, width: 0.38),
      ];
      final draft = RecipeTextParser.parse(TextLayout.joinPages([lines]));
      expect(draft.title, 'Linsen-Dal');
      expect(draft.ingredients.map((entry) => entry.text), [
        '200 g rote Linsen',
        '1 Zwiebel',
        '400 ml Kokosmilch',
      ]);
      expect(draft.steps, [
        'Zwiebel würfeln und in etwas Öl anbraten.',
        'Linsen und Kokosmilch zugeben, 20 Min. köcheln.',
      ]);
    });

    test('Tabelle Menge | Zutat wird zeilenweise gelesen', () {
      final lines = [
        _line('Mehl', 0.3, 0.20, width: 0.12),
        _line('250 g', 0.1, 0.201, width: 0.08),
        _line('Zucker', 0.3, 0.24, width: 0.14),
        _line('100 g', 0.1, 0.241, width: 0.08),
        _line('Eier', 0.3, 0.28, width: 0.1),
        _line('2', 0.12, 0.281, width: 0.03),
      ];
      expect(TextLayout.order(lines), ['250 g Mehl', '100 g Zucker', '2 Eier']);
    });

    test('größerer Abstand ergibt einen Absatz', () {
      final lines = [
        _line('Teig kneten.', 0.1, 0.10),
        _line('Eine Stunde gehen lassen.', 0.1, 0.13),
        _line('Brot backen.', 0.1, 0.25),
      ];
      expect(TextLayout.order(lines), [
        'Teig kneten.',
        'Eine Stunde gehen lassen.',
        '',
        'Brot backen.',
      ]);
    });

    test('hängender Einzug: Folgezeilen gehören zur Zutat davor', () {
      final lines = [
        _line('2 avocados, halved and', 0.1, 0.20, width: 0.3),
        _line('stoned', 0.12, 0.22, width: 0.1),
        _line('salt and freshly ground black', 0.1, 0.24, width: 0.31),
        _line('pepper', 0.12, 0.26, width: 0.08),
        _line('1 tomato, sliced', 0.1, 0.28, width: 0.2),
        // Rechtsbündige Menge, keine Folgezeile.
        _line('2 eggs', 0.12, 0.30, width: 0.1),
      ];
      expect(TextLayout.order(lines), [
        '2 avocados, halved and stoned',
        'salt and freshly ground black pepper',
        '1 tomato, sliced',
        '2 eggs',
      ]);
    });

    test('zentrierte Zeilen werden nicht verbunden', () {
      final lines = [
        _line('Mehl', 0.45, 0.20, width: 0.1),
        _line('Zucker und Vanille', 0.35, 0.22, width: 0.3),
        _line('Salz', 0.45, 0.24, width: 0.1),
        _line('etwas Butter', 0.4, 0.26, width: 0.2),
      ];
      expect(TextLayout.order(lines), [
        'Mehl',
        'Zucker und Vanille',
        'Salz',
        'etwas Butter',
      ]);
    });

    test('Einleitung über beide Spalten bleibt ein Absatz', () {
      final lines = [
        _line('Kartoffelpuffer', 0.3, 0.05, width: 0.4, height: 0.035),
        for (var row = 0; row < 4; row++)
          _line(
            'Einleitung Zeile ${row + 1} über die ganze Breite',
            0.1,
            0.12 + row * 0.022,
            width: 0.8,
            height: 0.016,
          ),
        _line('500 g Kartoffeln', 0.1, 0.25, width: 0.25),
        _line('1 Zwiebel', 0.1, 0.275, width: 0.2),
        _line('2 Eier', 0.1, 0.30, width: 0.2),
        _line('Kartoffeln reiben und', 0.45, 0.25, width: 0.4),
        _line('ausdrücken. Mit Zwiebel', 0.45, 0.275, width: 0.4),
        _line('und Eiern mischen.', 0.45, 0.30, width: 0.3),
      ];
      expect(TextLayout.order(lines), [
        'Kartoffelpuffer',
        '',
        'Einleitung Zeile 1 über die ganze Breite',
        'Einleitung Zeile 2 über die ganze Breite',
        'Einleitung Zeile 3 über die ganze Breite',
        'Einleitung Zeile 4 über die ganze Breite',
        '',
        '500 g Kartoffeln',
        '1 Zwiebel',
        '2 Eier',
        '',
        'Kartoffeln reiben und',
        'ausdrücken. Mit Zwiebel',
        'und Eiern mischen.',
      ]);
    });

    test('Fließtext: kurze Zeile mit Satzende schließt einen Absatz', () {
      final lines = [
        _line(
          'Den Teig in eine gefettete Form geben und',
          0.1,
          0.10,
          width: 0.8,
        ),
        _line(
          'glatt streichen, dann eine Stunde gehen lassen.',
          0.1,
          0.12,
          width: 0.79,
        ),
        _line('Im Ofen backen.', 0.1, 0.14, width: 0.25),
        _line(
          'Den Kuchen aus der Form lösen und vor dem',
          0.1,
          0.16,
          width: 0.8,
        ),
        _line(
          'Anschneiden vollständig abkühlen lassen, am besten',
          0.1,
          0.18,
          width: 0.8,
        ),
        _line('auf einem Gitter.', 0.1, 0.20, width: 0.3),
      ];
      expect(TextLayout.order(lines), [
        'Den Teig in eine gefettete Form geben und',
        'glatt streichen, dann eine Stunde gehen lassen.',
        'Im Ofen backen.',
        '',
        'Den Kuchen aus der Form lösen und vor dem',
        'Anschneiden vollständig abkühlen lassen, am besten',
        'auf einem Gitter.',
      ]);
    });

    test('leere Zeilen werden ignoriert', () {
      expect(TextLayout.order([_line('  ', 0.1, 0.1)]), isEmpty);
      expect(TextLayout.order(const []), isEmpty);
    });
  });

  group('TextLayout.joinPages', () {
    test('mehrere Bilder werden in Reihenfolge verbunden', () {
      final first = [_line('Zutaten', 0.1, 0.1), _line('1 Ei', 0.1, 0.14)];
      final second = [
        _line('Zubereitung', 0.1, 0.1),
        _line('Ei kochen.', 0.1, 0.14),
      ];
      expect(
        TextLayout.joinPages([first, const [], second]),
        'Zutaten\n1 Ei\n\nZubereitung\nEi kochen.',
      );
    });
  });
}
