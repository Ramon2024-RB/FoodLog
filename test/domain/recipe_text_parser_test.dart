import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/domain/recipe_text_parser.dart';

// Alle Rezepttexte sind für die Tests erfunden.

List<String> _items(RecipeDraft draft) => [
  for (final entry in draft.ingredients)
    entry.isHeading ? '## ${entry.text}' : entry.text,
];

void main() {
  test('Kochbuchseite einspaltig mit Silbentrennung und Seitenzahl', () {
    final draft = RecipeTextParser.parse('''
Kürbissuppe mit Ingwer
Für 4 Personen
Zubereitungszeit: 40 Min.

Zutaten
1 Hokkaidokürbis (ca. 1 kg)
2 Zwie-
beln
1 Stück Ingwer (ca. 3 cm)
2 EL Olivenöl
800 ml Gemüsebrühe
200 ml Kokosmilch
Salz
Pfeffer aus der Mühle

Zubereitung
1. Den Kürbis waschen, halbieren, entkernen und in
Würfel schneiden. Zwiebeln und Ingwer schälen und
fein hacken.
2. Das Öl in einem großen Topf erhitzen. Zwiebeln
und Ingwer darin glasig dünsten.
3. Kürbis zugeben, mit Brühe ablöschen und 20 Min.
köcheln lassen.
4. Kokosmilch einrühren, alles fein pürieren und abschmecken.
42
''');
    expect(draft.title, 'Kürbissuppe mit Ingwer');
    expect(draft.yieldCount, 4);
    expect(draft.yieldUnit, YieldUnit.portions);
    expect(draft.minutes, 40);
    expect(_items(draft), [
      '1 Hokkaidokürbis (ca. 1 kg)',
      '2 Zwiebeln',
      '1 Stück Ingwer (ca. 3 cm)',
      '2 EL Olivenöl',
      '800 ml Gemüsebrühe',
      '200 ml Kokosmilch',
      'Salz',
      'Pfeffer aus der Mühle',
    ]);
    expect(draft.steps, [
      'Den Kürbis waschen, halbieren, entkernen und in Würfel schneiden. '
          'Zwiebeln und Ingwer schälen und fein hacken.',
      'Das Öl in einem großen Topf erhitzen. Zwiebeln und Ingwer darin '
          'glasig dünsten.',
      'Kürbis zugeben, mit Brühe ablöschen und 20 Min. köcheln lassen.',
      'Kokosmilch einrühren, alles fein pürieren und abschmecken.',
    ]);
    expect(draft.unassigned, isEmpty);
  });

  test('Social-Media-Text mit Emojis, Hashtags und Kommentarzeilen', () {
    final draft = RecipeTextParser.parse('''
kuechen_wunder
Folgen
Original-Audio
One-Pot-Pasta mit Spinat 🍝🌿
Schnell, cremig und in 20 Minuten fertig! 😍
👉 Für 2 Portionen:
🍝 250 g Spaghetti
🧄 2 Knoblauchzehen
🧅 1 rote Zwiebel
🥛 200 ml Sahne
🌿 100 g Babyspinat
🧀 50 g Parmesan
🧂 Salz & Pfeffer
So geht's:
1️⃣ Zwiebel und Knoblauch fein hacken.
2️⃣ Alles außer Spinat und Käse mit 500 ml Wasser in einen Topf geben und 10 Minuten köcheln lassen.
3️⃣ Spinat und Parmesan unterrühren. Fertig! 🎉
Speichert euch das Rezept! 💾 Link in Bio
#onepot #pasta #schnellerezepte
@kochfreundin schau mal
https://www.example.com/rezept
1.234 Gefällt mir
Alle 56 Kommentare ansehen
vor 2 Tagen
''');
    expect(draft.title, 'One-Pot-Pasta mit Spinat');
    expect(draft.yieldCount, 2);
    expect(draft.yieldUnit, YieldUnit.portions);
    expect(_items(draft), [
      '250 g Spaghetti',
      '2 Knoblauchzehen',
      '1 rote Zwiebel',
      '200 ml Sahne',
      '100 g Babyspinat',
      '50 g Parmesan',
      'Salz & Pfeffer',
    ]);
    expect(draft.steps, [
      'Zwiebel und Knoblauch fein hacken.',
      'Alles außer Spinat und Käse mit 500 ml Wasser in einen Topf geben '
          'und 10 Minuten köcheln lassen.',
      'Spinat und Parmesan unterrühren. Fertig!',
    ]);
    expect(draft.notes, 'Schnell, cremig und in 20 Minuten fertig!');
    // Kommentare mit @-Namen, Links, Hashtags und Zähler sind entfernt.
    expect(draft.unassigned, isEmpty);
    final all = [
      draft.title,
      ..._items(draft),
      ...draft.steps,
      draft.notes,
      ...draft.unassigned,
    ].join(' ');
    for (final removed in ['#', '@', 'http', 'Gefällt', 'Kommentare', 'Bio']) {
      expect(all, isNot(contains(removed)));
    }
  });

  test('Thermomix-Angaben bleiben im Schritttext erhalten', () {
    final draft = RecipeTextParser.parse('''
Tomatensauce aus dem Mixtopf
Zutaten
1 Zwiebel, halbiert
1 Knoblauchzehe
20 g Olivenöl
1 Dose stückige Tomaten (400 g)
1 TL Salz
½ TL Zucker
Zubereitung
1. Zwiebel und Knoblauch in den Mixtopf geben, 5 Sek./Stufe 5 zerkleinern.
2. Öl zugeben und 3 Min./120°C/Stufe 1 dünsten.
3. Tomaten, Salz und Zucker zugeben und 15 Min./100°C/Linkslauf/Stufe 1
garen.
''');
    expect(_items(draft), hasLength(6));
    expect(_items(draft).last, '½ TL Zucker');
    expect(draft.steps, [
      'Zwiebel und Knoblauch in den Mixtopf geben, 5 Sek./Stufe 5 '
          'zerkleinern.',
      'Öl zugeben und 3 Min./120°C/Stufe 1 dünsten.',
      'Tomaten, Salz und Zucker zugeben und 15 Min./100°C/Linkslauf/Stufe 1 '
          'garen.',
    ]);
    // „3 Min.“ im Schritt ist keine Zubereitungszeit.
    expect(draft.minutes, isNull);
  });

  test('Zutaten mit Zwischenüberschriften, Bleche und Teilzeiten', () {
    final draft = RecipeTextParser.parse('''
Apfelkuchen vom Blech
Ergibt 1 Blech
Arbeitszeit: 30 Min. | Backzeit: 40 Min.
Zutaten
Für den Teig:
300 g Mehl
150 g Butter, kalt
100 g Zucker
1 Ei
Für den Belag:
1,5 kg Äpfel
1 Pck. Vanillezucker
1-2 TL Zimt
Zum Bestreuen
etwas Puderzucker
Zubereitung
Aus Mehl, Butter, Zucker und Ei einen glatten Teig kneten und 30 Min. kühlen.
Äpfel schälen, in Spalten schneiden und mit Vanillezucker und Zimt mischen.
Teig auf dem Blech ausrollen, Äpfel darauf verteilen und bei 180 °C etwa
40 Minuten backen.
Tipp: Dazu passt Schlagsahne.
''');
    expect(draft.yieldCount, 1);
    expect(draft.yieldUnit, YieldUnit.tray);
    expect(draft.minutes, 70);
    expect(_items(draft), [
      '## Für den Teig',
      '300 g Mehl',
      '150 g Butter, kalt',
      '100 g Zucker',
      '1 Ei',
      '## Für den Belag',
      '1,5 kg Äpfel',
      '1 Pck. Vanillezucker',
      '1-2 TL Zimt',
      '## Zum Bestreuen',
      'etwas Puderzucker',
    ]);
    expect(draft.steps, [
      'Aus Mehl, Butter, Zucker und Ei einen glatten Teig kneten und 30 Min. '
          'kühlen.',
      'Äpfel schälen, in Spalten schneiden und mit Vanillezucker und Zimt '
          'mischen.',
      'Teig auf dem Blech ausrollen, Äpfel darauf verteilen und bei 180 °C '
          'etwa 40 Minuten backen.',
    ]);
    expect(draft.notes, 'Dazu passt Schlagsahne.');
  });

  test('Rezept ohne Überschriften wird nach Mengen getrennt', () {
    final draft = RecipeTextParser.parse('''
Schneller Gurkensalat
1 Salatgurke
150 g Joghurt
½ Bund Dill
1 EL Zitronensaft
etwas Salz
Die Gurke in dünne Scheiben hobeln.
Joghurt mit Dill, Zitronensaft und Salz verrühren und mit den Gurken mischen.
Vor dem Servieren 10 Minuten ziehen lassen.
''');
    expect(draft.title, 'Schneller Gurkensalat');
    expect(_items(draft), [
      '1 Salatgurke',
      '150 g Joghurt',
      '½ Bund Dill',
      '1 EL Zitronensaft',
      'etwas Salz',
    ]);
    expect(draft.steps, hasLength(3));
    expect(draft.steps.first, 'Die Gurke in dünne Scheiben hobeln.');
  });

  test('Bruchzahlen, Spannen und Mengen ohne Zahl sind Zutaten', () {
    final draft = RecipeTextParser.parse('''
Pfannkuchen
½ l Milch
¼ TL Salz
1 1/2 EL Zucker
1-2 EL Öl zum Braten
2–3 Eier
eine Prise Muskat
etwas Butter
Salz und Pfeffer nach Belieben
Alles verrühren und portionsweise ausbacken.
''');
    expect(_items(draft), [
      '½ l Milch',
      '¼ TL Salz',
      '1 1/2 EL Zucker',
      '1-2 EL Öl zum Braten',
      '2–3 Eier',
      'eine Prise Muskat',
      'etwas Butter',
      'Salz und Pfeffer nach Belieben',
    ]);
    expect(draft.steps, ['Alles verrühren und portionsweise ausbacken.']);
  });

  test(
    'Großgeschriebene Überschriften, „Ergibt: 1 Brot“ und Menge am Ende',
    () {
      final draft = RecipeTextParser.parse('''
Dinkelbrot
Ergibt: 1 Brot
Zubereitung: 1 Std. 15 Min.
ZUTATEN
500 g Dinkelmehl
1 Würfel Hefe
400 ml lauwarmes Wasser
2 TL Salz
Mehl 50 g
Butter: 20 g
SO GEHT'S
Hefe im Wasser auflösen. Mit Mehl und Salz zu einem Teig verkneten.
Teig in eine gefettete Kastenform füllen und 45 Min. gehen lassen.

Bei 200 °C ca. 50 Min. backen.
''');
      expect(draft.yieldCount, 1);
      expect(draft.yieldUnit, YieldUnit.bread);
      expect(draft.minutes, 75);
      expect(_items(draft).skip(4), ['50 g Mehl', '20 g Butter']);
      expect(draft.steps, [
        'Hefe im Wasser auflösen. Mit Mehl und Salz zu einem Teig verkneten.',
        'Teig in eine gefettete Kastenform füllen und 45 Min. gehen lassen.',
        'Bei 200 °C ca. 50 Min. backen.',
      ]);
    },
  );

  test('Blog-Text mit Aufzählungen, Muffins und Gesamtzeit', () {
    final draft = RecipeTextParser.parse('''
Schoko-Muffins
Saftig und schnell gemacht.
Zutaten für 12 Muffins:
- 200 g Mehl
- 2 TL Backpulver
- 1/4 TL Natron
- 120 g Zucker
- 2 Eier
- 100 ml Öl
- 100 g Zartbitterschokolade, gehackt
Anleitung
- Den Backofen auf 180 Grad Ober-/Unterhitze vorheizen.
- Trockene Zutaten mischen.
- Eier und Öl verrühren und kurz unter die trockenen Zutaten heben.
- Schokolade unterheben, Teig in die Förmchen füllen und 20-25 Min. backen.
Gesamtzeit: 35 Minuten
''');
    expect(draft.yieldCount, 12);
    expect(draft.yieldUnit, YieldUnit.pieces);
    expect(draft.minutes, 35);
    expect(draft.notes, 'Saftig und schnell gemacht.');
    expect(_items(draft), hasLength(7));
    expect(draft.steps, hasLength(4));
    expect(draft.steps[1], 'Trockene Zutaten mischen.');
  });

  test('Umbrochene Zutaten und Rezeptteile ohne Doppelpunkt', () {
    final draft = RecipeTextParser.parse('''
Käsekuchen
Für eine Springform (26 cm)
Boden
200 g Butterkekse,
zerbröselt
80 g Butter
Füllung
750 g Magerquark
frische Zitronenschale
1 Päckchen Puddingpulver
(Vanille)
Zubereitung
Den Boden backen.
''');
    expect(draft.yieldCount, 1);
    expect(draft.yieldUnit, YieldUnit.cakes);
    expect(_items(draft), [
      '## Boden',
      '200 g Butterkekse, zerbröselt',
      '80 g Butter',
      '## Füllung',
      '750 g Magerquark',
      'frische Zitronenschale',
      '1 Päckchen Puddingpulver (Vanille)',
    ]);
  });

  test('Schritte ohne Nummern: Absätze und Satzenden trennen', () {
    final draft = RecipeTextParser.parse('''
Ofengemüse
Zutaten
600 g Kartoffeln
2 Karotten
3 EL Olivenöl
Zubereitung
Den Ofen auf 200 °C vorheizen. Kartoffeln und
Karotten in Spalten schneiden

und mit dem Öl mischen.
Auf einem Blech etwa 35 Minuten
rösten.
''');
    expect(draft.steps, [
      'Den Ofen auf 200 °C vorheizen. Kartoffeln und Karotten in Spalten '
          'schneiden',
      'und mit dem Öl mischen.',
      'Auf einem Blech etwa 35 Minuten rösten.',
    ]);
  });

  test('Schrittnummern als eigene Zeile und „Schritt 2“', () {
    final draft = RecipeTextParser.parse('''
Linsensuppe
Zubereitung
1
Linsen waschen.
Schritt 2: Mit Brühe aufkochen.
3.
20 Min. köcheln lassen.
''');
    expect(draft.steps, [
      'Linsen waschen.',
      'Mit Brühe aufkochen.',
      '20 Min. köcheln lassen.',
    ]);
  });

  test('Unsichere Zeilen landen in „Nicht zugeordnet“', () {
    final draft = RecipeTextParser.parse('''
Linsensalat
vegan
einfach
200 g Linsen
1 Bund Frühlingszwiebeln
3 EL Essig
Linsen weich kochen, abgießen und abkühlen lassen.
Mit Frühlingszwiebeln und Essig mischen.
Schwierigkeit: leicht
''');
    expect(draft.title, 'Linsensalat');
    expect(draft.unassigned, ['vegan', 'einfach']);
    expect(_items(draft), hasLength(3));
    expect(draft.steps, hasLength(2));
    expect(draft.notes, 'Schwierigkeit: leicht');
  });

  test('Titel über zwei Zeilen, Zutaten direkt nach der Überschrift', () {
    final draft = RecipeTextParser.parse('''
Cremige Polenta
mit Pilzen
Zutaten: 250 g Polenta
1 l Gemüsebrühe
Zubereitung (ca. 25 Min.)
Brühe aufkochen und die Polenta einrühren.
''');
    expect(draft.title, 'Cremige Polenta mit Pilzen');
    expect(_items(draft), ['250 g Polenta', '1 l Gemüsebrühe']);
    expect(draft.minutes, 25);
    expect(draft.steps, ['Brühe aufkochen und die Polenta einrühren.']);
  });

  test('„1 Stück Ingwer“ ist eine Zutat, kein „Ergibt“', () {
    final draft = RecipeTextParser.parse('''
Ingwertee
1 Stück Ingwer
500 ml Wasser
Ingwer in Scheiben schneiden und 10 Minuten im Wasser ziehen lassen.
''');
    expect(draft.yieldCount, isNull);
    expect(_items(draft), ['1 Stück Ingwer', '500 ml Wasser']);
  });

  test('Text ohne Rezeptinhalt ergibt einen leeren Vorschlag', () {
    expect(RecipeTextParser.parse('').isEmpty, isTrue);
    expect(
      RecipeTextParser.parse(
        '#food #lecker\n@kochfan\n1.234 Gefällt mir\nAntworten',
      ).isEmpty,
      isTrue,
    );
  });

  test('Bindestrich am Zeilenende vor „und“ bleibt erhalten', () {
    final draft = RecipeTextParser.parse('''
Bunter Salat
Zubereitung
Obst-
und Gemüsestücke mischen. Vanille-
Zucker darüberstreuen.
''');
    expect(draft.steps, [
      'Obst- und Gemüsestücke mischen. Vanille-Zucker darüberstreuen.',
    ]);
  });

  test('Schlagwort nach den Zutaten ist keine Fortsetzung', () {
    final draft = RecipeTextParser.parse('''
Ofenkartoffeln
Zutaten
600 g Kartoffeln
Salz & Pfeffer
vegetarisch
2 Zwiebeln
gehackt
Zubereitung
Alles im Ofen backen.
''');
    expect(_items(draft), [
      '600 g Kartoffeln',
      'Salz & Pfeffer',
      '2 Zwiebeln gehackt',
    ]);
    expect(draft.unassigned, ['vegetarisch']);
  });
}
