import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/domain/metric_conversion.dart';
import 'package:foodlog/domain/recipe_language.dart';
import 'package:foodlog/domain/recipe_text_parser.dart';
import 'package:foodlog/domain/recipe_translation.dart';
import 'package:foodlog/domain/text_layout.dart';

// Nachgebaute Kochbuchseiten, wie die Texterkennung sie liefert: einzelne
// Zeilen mit normierter Lage (Ursprung oben links). Alle Rezepttexte sind
// für die Tests erfunden.

const double _lineHeight = 0.016;
const double _lineStep = 0.022;
const double _paragraphStep = 0.038;

/// Breite einer Zeile aus der Zeichenzahl, höchstens [maxWidth].
double _widthOf(String text, double charWidth, double maxWidth) {
  final width = text.length * charWidth;
  return width > maxWidth ? maxWidth : width;
}

/// Setzt Absätze einer Spalte untereinander. Eine Zeile mit führenden
/// Leerzeichen steht eingerückt (hängender Einzug).
List<RecognizedLine> _column(
  List<List<String>> paragraphs, {
  required double left,
  required double top,
  required double maxWidth,
  double charWidth = 0.0068,
  double indent = 0.018,
}) {
  final lines = <RecognizedLine>[];
  var y = top;
  for (final (index, paragraph) in paragraphs.indexed) {
    if (index > 0) y += _paragraphStep - _lineStep;
    for (final raw in paragraph) {
      final indented = raw.startsWith('  ');
      final text = raw.trim();
      final x = indented ? left + indent : left;
      lines.add(
        RecognizedLine(
          text,
          left: x,
          top: y,
          width: _widthOf(text, charWidth, maxWidth - (x - left)),
          height: _lineHeight,
        ),
      );
      y += _lineStep;
    }
  }
  return lines;
}

/// Erfundene englische Kochbuchseite im Aufbau einer typischen Seite:
/// zweizeiliger Titel (Originaltitel und englischer Untertitel),
/// Einleitung über die ganze Breite, links eine schmale Zutatenspalte ohne
/// Überschrift mit hängendem Einzug und „MAKES 2“, rechts die Zubereitung
/// in Absätzen ohne Nummern und zuletzt „VEGAN VERSION“.
List<RecognizedLine> _cookbookPage() {
  final title = [
    const RecognizedLine(
      'SOLMACKA',
      left: 0.36,
      top: 0.05,
      width: 0.28,
      height: 0.034,
    ),
    const RecognizedLine(
      'TOASTED RYE WITH BEETROOT & HERB CHEESE',
      left: 0.2,
      top: 0.095,
      width: 0.6,
      height: 0.02,
    ),
  ];
  final intro = _column(
    [
      [
        'On long summer evenings at the lake house there was always a plate',
        'of these open sandwiches waiting on the porch table, and nobody ever',
        'asked who had made them. The recipe travelled from one notebook to',
        'the next, each cook adding a little more cheese or swapping the',
        'leaves for whatever grew by the fence. It is less a recipe than a',
        'habit, and it tastes best eaten outside with cold fingers and a',
        'warm cup of tea close at hand.',
      ],
    ],
    left: 0.08,
    top: 0.15,
    maxWidth: 0.84,
    charWidth: 0.0125,
  );
  final ingredients = _column(
    [
      [
        'soft butter, for spreading',
        '2 slices of sourdough rye, or 4',
        '  thinner slices (any sturdy bread',
        '  works – a very dry crispbread',
        '  will crumble when you cut it)',
        '2 cooked beetroots, peeled and',
        '  thinly sliced',
        '2–3 tablespoons soft herb cheese',
        '  (or cream cheese with chives)',
        '1 small red onion, sliced (optional)',
        '2 hard-boiled eggs, cooked until',
        '  the yolks are just set, i.e., still a',
        '  little soft in the centre',
        'salt and freshly ground black',
        '  pepper',
        'a handful of rocket or other leaves,',
        '  to garnish',
      ],
      ['MAKES 2'],
    ],
    left: 0.08,
    top: 0.36,
    maxWidth: 0.26,
  );
  final method = _column(
    [
      [
        'Toast the bread on both sides under a pre-',
        'heated grill until it is crisp at the edges, then leave it to cool',
        'for a minute so the butter does not melt straight away. Spread each',
        'slice gen-',
        'erously with butter.',
      ],
      [
        'Stir the herb cheese until smooth and spread it thickly over the',
        'buttered bread, right to the edges.',
      ],
      [
        'Lay the beetroot slices on top so that they overlap a little, then',
        'scatter over the onion, if using, and the sun-dried tomatoes on top.',
        'Season with salt and pepper.',
      ],
      [
        'Halve the eggs and place them yolk side up on the sandwiches.',
        'Garnish with the rocket leaves and serve straight away.',
      ],
      [
        'VEGAN VERSION Leave out the eggs, use a plant-based spread instead',
        'of butter and swap the herb cheese for mashed white beans.',
      ],
    ],
    left: 0.40,
    top: 0.36,
    maxWidth: 0.52,
  );
  return [
    // Die Texterkennung liefert die Zeilen nicht in Lesereihenfolge.
    ...method.reversed,
    ...ingredients,
    ...intro.reversed,
    ...title,
    const RecognizedLine(
      '64',
      left: 0.49,
      top: 0.95,
      width: 0.03,
      height: 0.015,
    ),
  ];
}

/// Dieselbe Seite leicht schräg fotografiert: Der linke Rand wandert nach
/// unten um [shift] nach rechts.
List<RecognizedLine> _skewed(List<RecognizedLine> page, double shift) => [
  for (final line in page)
    RecognizedLine(
      line.text,
      left: line.left + line.top * shift,
      top: line.top,
      width: line.width,
      height: line.height,
    ),
];

List<String> _items(RecipeDraft draft) => [
  for (final entry in draft.ingredients)
    entry.isHeading ? '## ${entry.text}' : entry.text,
];

void main() {
  group('zweispaltige Kochbuchseite ohne Überschriften', () {
    late RecipeDraft draft;

    setUp(() {
      draft = RecipeTextParser.parse(TextLayout.joinPages([_cookbookPage()]));
    });

    test('Titel und Untertitel', () {
      expect(draft.language, RecipeLanguage.english);
      expect(draft.title, 'SOLMACKA');
      expect(
        draft.notes.split('\n').first,
        'TOASTED RYE WITH BEETROOT & HERB CHEESE',
      );
    });

    test('Einleitung als ein Absatz in den Notizen', () {
      final notes = draft.notes.split('\n');
      expect(
        notes[1],
        'On long summer evenings at the lake house there was always a plate '
        'of these open sandwiches waiting on the porch table, and nobody ever '
        'asked who had made them. The recipe travelled from one notebook to '
        'the next, each cook adding a little more cheese or swapping the '
        'leaves for whatever grew by the fence. It is less a recipe than a '
        'habit, and it tastes best eaten outside with cold fingers and a '
        'warm cup of tea close at hand.',
      );
    });

    test('Zutaten mit Folgezeilen und ohne Mengenangabe', () {
      expect(_items(draft), [
        'soft butter, for spreading',
        '2 slices of sourdough rye, or 4 thinner slices (any sturdy bread '
            'works – a very dry crispbread will crumble when you cut it)',
        '2 cooked beetroots, peeled and thinly sliced',
        '2–3 tablespoons soft herb cheese (or cream cheese with chives)',
        '1 small red onion, sliced (optional)',
        '2 hard-boiled eggs, cooked until the yolks are just set, i.e., '
            'still a little soft in the centre',
        'salt and freshly ground black pepper',
        'a handful of rocket or other leaves, to garnish',
      ]);
    });

    test('„MAKES 2“ wird zur Menge', () {
      expect(draft.yieldCount, 2);
      expect(draft.yieldUnit, YieldUnit.pieces);
    });

    test('ein Schritt je Absatz, Silbentrennung zusammengeführt', () {
      expect(draft.steps, [
        'Toast the bread on both sides under a preheated grill until it is '
            'crisp at the edges, then leave it to cool for a minute so the '
            'butter does not melt straight away. Spread each slice '
            'generously with butter.',
        'Stir the herb cheese until smooth and spread it thickly over the '
            'buttered bread, right to the edges.',
        'Lay the beetroot slices on top so that they overlap a little, then '
            'scatter over the onion, if using, and the sun-dried tomatoes on '
            'top. Season with salt and pepper.',
        'Halve the eggs and place them yolk side up on the sandwiches. '
            'Garnish with the rocket leaves and serve straight away.',
      ]);
    });

    test('„VEGAN VERSION“ landet in den Notizen', () {
      expect(
        draft.notes.split('\n').last,
        'VEGAN VERSION Leave out the eggs, use a plant-based spread instead '
        'of butter and swap the herb cheese for mashed white beans.',
      );
      expect(draft.unassigned, isEmpty);
    });

    test('Umrechnung der Mengen', () {
      final converted = MetricConversion.apply(draft);
      expect(
        _items(converted)[3],
        '2–3 EL soft herb cheese (or cream cheese with chives)',
      );
      expect(_items(converted)[1], _items(draft)[1]);
    });

    test('Übersetzung trennt Menge und Name der zusammengefügten Zutaten', () {
      final parts = RecipeTranslation.splitIngredient(
        draft.ingredients[3].text,
      );
      expect(parts.amount, '2–3 EL ');
      expect(parts.name, 'soft herb cheese (or cream cheese with chives)');
      final noAmount = RecipeTranslation.splitIngredient(
        draft.ingredients[6].text,
      );
      expect(noAmount.amount, '');
      expect(noAmount.name, 'salt and freshly ground black pepper');
    });
  });

  test('schräg fotografierte Seite ergibt dieselben Zutaten und Schritte', () {
    final straight = RecipeTextParser.parse(
      TextLayout.joinPages([_cookbookPage()]),
    );
    final skewed = RecipeTextParser.parse(
      TextLayout.joinPages([_skewed(_cookbookPage(), 0.03)]),
    );
    expect(_items(skewed), _items(straight));
    expect(skewed.steps, straight.steps);
    expect(skewed.notes, straight.notes);
  });

  test('einspaltige Seite mit Überschriften und nummerierten Schritten', () {
    final page = _column(
      [
        ['Lemon Rice'],
        ['Serves 4'],
        [
          'Ingredients',
          '300 g long-grain rice',
          '1 lemon, zested and juiced',
          '2 tbsp butter',
          'a handful of parsley, chopped',
        ],
        [
          'Method',
          '1. Rinse the rice and cook it in plenty of salted water for 10',
          'minutes, then drain well.',
          '2. Stir in the butter, lemon zest and juice.',
          '3. Scatter over the parsley and serve.',
        ],
      ],
      left: 0.1,
      top: 0.08,
      maxWidth: 0.8,
      charWidth: 0.012,
    );
    final draft = RecipeTextParser.parse(TextLayout.joinPages([page]));
    expect(draft.title, 'Lemon Rice');
    expect(draft.yieldCount, 4);
    expect(draft.notes, isEmpty);
    expect(_items(draft), [
      '300 g long-grain rice',
      '1 lemon, zested and juiced',
      '2 tbsp butter',
      'a handful of parsley, chopped',
    ]);
    expect(draft.steps, [
      'Rinse the rice and cook it in plenty of salted water for 10 minutes, '
          'then drain well.',
      'Stir in the butter, lemon zest and juice.',
      'Scatter over the parsley and serve.',
    ]);
  });

  test('eingefügter Text: Menge vor der Einleitung, Absätze, „TIP“', () {
    final draft = RecipeTextParser.parse('''
Herb Flatbreads
Serves 4–6

These soft flatbreads are what we make when the bread bin is empty and
dinner is already on the stove. They take minutes and need no yeast,
so there is really no excuse not to make them.

250 g plain flour
1 tsp baking powder
½ tsp salt
150 g natural yoghurt
a small bunch of parsley, finely
chopped

Mix the flour, baking powder and salt in a bowl, then stir in the
yoghurt and parsley until the dough comes together.

Divide into six pieces and roll each out thinly. Cook in a hot dry pan
for 2 minutes on each side.

TIP If you have any left over, wrap them in a tea towel and warm them
in the oven the next day.
''');
    expect(draft.yieldCount, 4);
    expect(draft.yieldUnit, YieldUnit.portions);
    expect(draft.notes.split('\n'), [
      'These soft flatbreads are what we make when the bread bin is empty and '
          'dinner is already on the stove. They take minutes and need no '
          'yeast, so there is really no excuse not to make them.',
      'TIP If you have any left over, wrap them in a tea towel and warm them '
          'in the oven the next day.',
    ]);
    expect(_items(draft), [
      '250 g plain flour',
      '1 tsp baking powder',
      '½ tsp salt',
      '150 g natural yoghurt',
      'a small bunch of parsley, finely chopped',
    ]);
    expect(draft.steps, [
      'Mix the flour, baking powder and salt in a bowl, then stir in the '
          'yoghurt and parsley until the dough comes together.',
      'Divide into six pieces and roll each out thinly. Cook in a hot dry pan '
          'for 2 minutes on each side.',
    ]);
  });

  test('deutscher Hinweis „TIPP“ und Variante landen in den Notizen', () {
    final draft = RecipeTextParser.parse('''
Linsensalat
Für 4 Personen
Zutaten
200 g Berglinsen
1 rote Zwiebel
3 EL Essig
Zubereitung
Linsen 20 Minuten garen und abtropfen lassen.
Zwiebel würfeln und mit Essig unter die Linsen heben.

TIPP Der Salat schmeckt am nächsten Tag noch besser.

Variante: Mit gerösteten Walnüssen bestreuen.
''');
    expect(draft.steps, [
      'Linsen 20 Minuten garen und abtropfen lassen.',
      'Zwiebel würfeln und mit Essig unter die Linsen heben.',
    ]);
    expect(draft.notes.split('\n'), [
      'TIPP Der Salat schmeckt am nächsten Tag noch besser.',
      'Mit gerösteten Walnüssen bestreuen.',
    ]);
  });

  test('Satz vor der Zutatenliste im selben Absatz bleibt eine Notiz', () {
    final draft = RecipeTextParser.parse('''
Schneller Rührkuchen
Ein Kuchen für spontane Gäste.
200 g Mehl
150 g Zucker
3 Eier
1 Päckchen Backpulver
''');
    expect(draft.notes, 'Ein Kuchen für spontane Gäste.');
    expect(_items(draft), [
      '200 g Mehl',
      '150 g Zucker',
      '3 Eier',
      '1 Päckchen Backpulver',
    ]);
    expect(draft.steps, isEmpty);
  });

  test('„Ergibt“-Angaben in englischen und deutschen Kochbüchern', () {
    for (final (line, count, unit) in [
      ('MAKES 2', 2, YieldUnit.pieces),
      ('SERVES 4', 4, YieldUnit.portions),
      ('SERVES 4–6', 4, YieldUnit.portions),
      ('MAKES 12 COOKIES', 12, YieldUnit.pieces),
      ('Makes about 20', 20, YieldUnit.pieces),
      ('FOR 4', 4, YieldUnit.portions),
      ('Für 4', 4, YieldUnit.portions),
      ('Für 4 Personen', 4, YieldUnit.portions),
      ('Ergibt 12 Stück', 12, YieldUnit.pieces),
    ]) {
      final draft = RecipeTextParser.parse('Probe\n$line\n200 g Mehl');
      expect((draft.yieldCount, draft.yieldUnit), (count, unit), reason: line);
    }
  });
}
