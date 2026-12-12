import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/domain/metric_conversion.dart';
import 'package:foodlog/domain/recipe_language.dart';
import 'package:foodlog/domain/recipe_text_parser.dart';
import 'package:foodlog/domain/text_layout.dart';

// Alle Rezepttexte sind für die Tests erfunden.

List<String> _items(RecipeDraft draft) => [
  for (final entry in draft.ingredients)
    entry.isHeading ? '## ${entry.text}' : entry.text,
];

void main() {
  test('US-Backrezept mit cups, sticks und °F', () {
    final draft = RecipeTextParser.parse('''
Brown Butter Chocolate Chip Cookies
Makes 24 cookies
Prep time: 15 minutes | Bake: 12 minutes

Ingredients
2 1/4 cups all-purpose flour
1 tsp baking soda
1/2 tsp salt
1 cup (2 sticks) unsalted butter, softened
3/4 cup granulated sugar
3/4 cup packed brown sugar
2 large eggs
1 Tbsp vanilla extract
2 cups semisweet chocolate chips

Directions
1. Preheat the oven to 375°F. Line two baking sheets with
parchment paper.
2. Whisk the flour, baking soda and salt in a bowl.
3. Beat the butter and both sugars until creamy. Add the eggs
one at a time, then the vanilla.
4. Drop rounded tablespoons onto the sheets and bake for 9 to 11
minutes, until golden.
''');
    expect(draft.language, RecipeLanguage.english);
    expect(draft.title, 'Brown Butter Chocolate Chip Cookies');
    expect(draft.yieldCount, 24);
    expect(draft.yieldUnit, YieldUnit.pieces);
    expect(draft.minutes, 27);
    expect(_items(draft), [
      '2 1/4 cups all-purpose flour',
      '1 tsp baking soda',
      '1/2 tsp salt',
      '1 cup (2 sticks) unsalted butter, softened',
      '3/4 cup granulated sugar',
      '3/4 cup packed brown sugar',
      '2 large eggs',
      '1 Tbsp vanilla extract',
      '2 cups semisweet chocolate chips',
    ]);
    expect(draft.steps, [
      'Preheat the oven to 375°F. Line two baking sheets with parchment '
          'paper.',
      'Whisk the flour, baking soda and salt in a bowl.',
      'Beat the butter and both sugars until creamy. Add the eggs one at a '
          'time, then the vanilla.',
      'Drop rounded tablespoons onto the sheets and bake for 9 to 11 '
          'minutes, until golden.',
    ]);
    expect(draft.unassigned, isEmpty);

    final converted = MetricConversion.apply(draft);
    expect(_items(converted), [
      '270 g all-purpose flour',
      '1 TL baking soda',
      '1/2 TL salt',
      '225 g unsalted butter, softened',
      '150 g granulated sugar',
      '160 g packed brown sugar',
      '2 large eggs',
      '1 EL vanilla extract',
      '340 g semisweet chocolate chips',
    ]);
    expect(converted.steps.first, startsWith('Preheat the oven to 190 °C.'));
  });

  test('britisches Rezept mit g/ml, Gasstufe und Zwischenüberschriften', () {
    final draft = RecipeTextParser.parse('''
Lemon Drizzle Traybake
Serves 12
Prep 20 mins
Cook 40 mins

For the sponge
225g softened butter
225g caster sugar
4 eggs
275g self-raising flour
2 tsp baking powder
4 tbsp milk
zest of 2 lemons

For the drizzle
juice of 2 lemons
175g granulated sugar

Method
Step 1
Heat the oven to 180°C/160°C fan/gas mark 4. Grease and line a traybake
tin.
Step 2
Beat all the sponge ingredients together until smooth, then spoon into
the tin.
Step 3
Bake for 35-40 minutes until golden. Mix the drizzle and pour over the
warm cake.
''');
    expect(draft.language, RecipeLanguage.english);
    expect(draft.yieldCount, 12);
    expect(draft.yieldUnit, YieldUnit.portions);
    expect(draft.minutes, 60);
    expect(_items(draft), [
      '## For the sponge',
      '225g softened butter',
      '225g caster sugar',
      '4 eggs',
      '275g self-raising flour',
      '2 tsp baking powder',
      '4 tbsp milk',
      'zest of 2 lemons',
      '## For the drizzle',
      'juice of 2 lemons',
      '175g granulated sugar',
    ]);
    expect(draft.steps, hasLength(3));
    expect(draft.steps.first, startsWith('Heat the oven to 180°C/160°C fan'));
    // Gramm bleiben, Celsius bleibt; nur Löffel werden EL/TL.
    final converted = MetricConversion.apply(draft);
    expect(converted.steps, draft.steps);
    expect(_items(converted)[5], '2 TL baking powder');
    expect(_items(converted)[1], '225g softened butter');
  });

  test('Eintopf mit Dosen, Bereichen, Prise, „to taste“ und Notizen', () {
    final draft = RecipeTextParser.parse('''
Weeknight Chili
Serves 4 to 6
Total time: 1 hour 15 minutes

INGREDIENTS
2 tablespoons olive oil
1 large onion, diced
3 cloves garlic, minced
1 1/2 lb ground beef
2 (15-ounce) cans kidney beans,
drained and rinsed
1 (28 oz) can crushed tomatoes
2 to 3 Tbsp chili powder
a pinch of cayenne
salt and pepper to taste
1 cup beef broth

INSTRUCTIONS
Heat the oil in a large pot over medium heat. Add the onion and cook until soft, about 5 minutes.
Add the garlic and beef and cook until browned.
Stir in the remaining ingredients, bring to a simmer and cook for 45 minutes.

Notes
Leftovers keep for 3 days in the fridge.
''');
    expect(draft.title, 'Weeknight Chili');
    expect(draft.yieldCount, 4);
    expect(draft.minutes, 75);
    expect(_items(draft), [
      '2 tablespoons olive oil',
      '1 large onion, diced',
      '3 cloves garlic, minced',
      '1 1/2 lb ground beef',
      '2 (15-ounce) cans kidney beans, drained and rinsed',
      '1 (28 oz) can crushed tomatoes',
      '2 to 3 Tbsp chili powder',
      'a pinch of cayenne',
      'salt and pepper to taste',
      '1 cup beef broth',
    ]);
    expect(draft.steps, hasLength(3));
    expect(draft.notes, 'Leftovers keep for 3 days in the fridge.');
    expect(_items(MetricConversion.apply(draft)), [
      '2 EL olive oil',
      '1 large onion, diced',
      '3 Zehen garlic, minced',
      '680 g ground beef',
      '2 Dosen (je 425 g) kidney beans, drained and rinsed',
      '1 Dose (795 g) crushed tomatoes',
      '2–3 EL chili powder',
      '1 Prise cayenne',
      'salt and pepper to taste',
      '240 ml beef broth',
    ]);
  });

  test('nachgestellte Mengen, Kleinschreibung und Schritte ohne '
      'Überschrift', () {
    final draft = RecipeTextParser.parse('''
Banana Bread
Makes 1 loaf
Prep 15 min | Bake 60 min

Flour, 2 cups
Sugar, ¾ cup
3 ripe bananas, mashed
1 tsp baking soda
½ c. milk
1 stick butter, melted
cinnamon

Mix the bananas with the melted butter and the milk in a large bowl.
Stir in the dry ingredients until just combined.
Bake at 350 F in a greased 9x5-inch loaf pan for 1 hour.
''');
    expect(draft.yieldCount, 1);
    expect(draft.yieldUnit, YieldUnit.bread);
    expect(draft.minutes, 75);
    expect(_items(draft), [
      '2 cups Flour',
      '¾ cup Sugar',
      '3 ripe bananas, mashed',
      '1 tsp baking soda',
      '½ c. milk',
      '1 stick butter, melted',
      'cinnamon',
    ]);
    expect(draft.steps, hasLength(3));
    final converted = MetricConversion.apply(draft);
    expect(_items(converted).take(2), ['240 g Flour', '150 g Sugar']);
    expect(
      converted.steps.last,
      'Bake at 175 °C in a greased 9x5-inch (23 x 13 cm) loaf pan for '
      '1 hour.',
    );
  });

  test('„Serves“, „Makes“ und „Yield“ in verschiedenen Formen', () {
    for (final (line, count, unit) in [
      ('Serves 4', 4, YieldUnit.portions),
      ('Serves: 6', 6, YieldUnit.portions),
      ('Serves 4 to 6', 4, YieldUnit.portions),
      ('Feeds 8', 8, YieldUnit.portions),
      ('Makes 24 cookies', 24, YieldUnit.pieces),
      ('Makes 12', 12, YieldUnit.pieces),
      ('Makes 12 slices', 12, YieldUnit.pieces),
      ('Makes about 2 dozen', 24, YieldUnit.pieces),
      ('Makes one 9-inch cake', 1, YieldUnit.cakes),
      ('Makes 2 loaves', 2, YieldUnit.bread),
      ('Yield: 8 servings', 8, YieldUnit.portions),
      ('Servings: 4', 4, YieldUnit.portions),
    ]) {
      final draft = RecipeTextParser.parse(
        'Easy Muffins\n$line\nIngredients\n2 cups flour\n1 cup milk\n'
        '2 eggs\nMethod\nMix everything and bake until golden.',
      );
      expect((draft.yieldCount, draft.yieldUnit), (count, unit), reason: line);
    }
  });

  test('Zeitangaben auf Englisch', () {
    for (final (line, minutes) in [
      ('Total time: 1 hour 15 minutes', 75),
      ('Prep time: 10 mins | Cook time: 20 mins', 30),
      ('Ready in 45 minutes', 45),
      ('Prep: 15 min', 15),
      ('Cook time: 1 hr 10 min', 70),
      ('Bake: 25-30 minutes', 30),
      ('Total: 2 hours', 120),
    ]) {
      final draft = RecipeTextParser.parse(
        'Simple Soup\n$line\nIngredients\n1 onion\n2 cups stock\n'
        'Method\nCook everything until soft.',
      );
      expect(draft.minutes, minutes, reason: line);
    }
  });

  test('„Bake 25 minutes until golden.“ bleibt ein Schritt', () {
    final draft = RecipeTextParser.parse('''
Quick Scones
Ingredients
2 cups flour
1/2 cup milk
Method
Mix the flour with the milk.
Bake 25 minutes until golden.
''');
    expect(draft.minutes, isNull);
    expect(draft.steps, [
      'Mix the flour with the milk.',
      'Bake 25 minutes until golden.',
    ]);
  });

  test('Überschriften: Instructions, Preparation, Steps, To serve, Tips', () {
    final draft = RecipeTextParser.parse('''
Garlic Noodles
Ingredients:
8 oz spaghetti
4 tbsp butter
6 cloves garlic, minced
To serve
grated parmesan
chopped parsley
Preparation
Step 1: Cook the spaghetti in salted water until al dente.
Step 2: Melt the butter, add the garlic and toss with the noodles.
Tips
Add chili flakes for some heat.
''');
    expect(_items(draft), [
      '8 oz spaghetti',
      '4 tbsp butter',
      '6 cloves garlic, minced',
      '## To serve',
      'grated parmesan',
      'chopped parsley',
    ]);
    expect(draft.steps, [
      'Cook the spaghetti in salted water until al dente.',
      'Melt the butter, add the garlic and toss with the noodles.',
    ]);
    expect(draft.notes, 'Add chili flakes for some heat.');
  });

  test('umbrochene Zusätze gehören zur Zutat davor, „chopped parsley“ '
      'nicht', () {
    final draft = RecipeTextParser.parse('''
Vegetable Stew
Ingredients
2 cups carrots,
finely chopped
1 lb potatoes
peeled and cut into 1-inch cubes
grated parmesan
chopped parsley
Method
Cook everything until soft.
''');
    expect(_items(draft), [
      '2 cups carrots, finely chopped',
      '1 lb potatoes peeled and cut into 1-inch cubes',
      'grated parmesan',
      'chopped parsley',
    ]);
  });

  test('„Preparation time“ ist keine Überschrift für die Schritte', () {
    final draft = RecipeTextParser.parse('''
Herb Omelette
Preparation time 10 minutes
Ingredients
3 eggs
1 tbsp butter
a handful of herbs
Instructions
1. Beat the eggs.
2. Melt the butter and cook the eggs with the herbs.
''');
    expect(draft.minutes, 10);
    expect(draft.ingredients, hasLength(3));
    expect(draft.steps, hasLength(2));
  });

  test('zweispaltige englische Kochbuchseite (Texterkennung)', () {
    RecognizedLine line(String text, double left, double top, double width) =>
        RecognizedLine(text, left: left, top: top, width: width, height: 0.02);
    final text = TextLayout.joinPages([
      [
        line('Roasted Tomato Soup', 0.1, 0.05, 0.6),
        line('Serves 4', 0.1, 0.09, 0.2),
        line('INGREDIENTS', 0.1, 0.15, 0.25),
        line('2 lb ripe tomatoes, halved', 0.1, 0.18, 0.33),
        line('1 onion, quartered', 0.1, 0.21, 0.3),
        line('4 cloves garlic', 0.1, 0.24, 0.25),
        line('3 tbsp olive oil', 0.1, 0.27, 0.27),
        line('2 cups vegetable stock', 0.1, 0.30, 0.33),
        line('salt and pepper to taste', 0.1, 0.33, 0.34),
        line('METHOD', 0.55, 0.15, 0.2),
        line('1. Preheat the oven to 400°F.', 0.55, 0.18, 0.4),
        line('2. Roast the tomatoes, onion and', 0.55, 0.21, 0.4),
        line('garlic with the oil for 40 minutes.', 0.55, 0.24, 0.4),
        line('3. Blend with the stock and season.', 0.55, 0.27, 0.4),
        line('112', 0.48, 0.95, 0.04),
      ],
    ]);
    final draft = RecipeTextParser.parse(text);
    expect(draft.language, RecipeLanguage.english);
    expect(draft.title, 'Roasted Tomato Soup');
    expect(draft.yieldCount, 4);
    expect(_items(draft), [
      '2 lb ripe tomatoes, halved',
      '1 onion, quartered',
      '4 cloves garlic',
      '3 tbsp olive oil',
      '2 cups vegetable stock',
      'salt and pepper to taste',
    ]);
    expect(draft.steps, [
      'Preheat the oven to 400°F.',
      'Roast the tomatoes, onion and garlic with the oil for 40 minutes.',
      'Blend with the stock and season.',
    ]);
    final converted = MetricConversion.apply(draft);
    expect(_items(converted).first, '905 g ripe tomatoes, halved');
    expect(_items(converted)[4], '480 ml vegetable stock');
    expect(converted.steps.first, 'Preheat the oven to 205 °C.');
  });

  test('Kochbuchseite einspaltig mit Einleitung, Großbuchstaben-Gruppen und '
      'Seitenzahl', () {
    final draft = RecipeTextParser.parse('''
Apple Crumble Pie
This easy pie is a family favourite in autumn, served warm with custard.
Serves 8
FOR THE CRUST
1 1/4 cups all-purpose flour
1/2 cup cold butter, cubed
3-4 tbsp ice water
FOR THE FILLING
6 apples, peeled and sliced
1/3 cup sugar
1 tsp cinnamon
Method
1. Rub the butter into the flour, add the water and chill for 30 minutes.
2. Roll out the dough and line a 9-inch pie dish.
3. Fill with the apples, sugar and cinnamon and bake at 375°F for 45 minutes.
87
''');
    expect(draft.title, 'Apple Crumble Pie');
    expect(draft.notes, startsWith('This easy pie is a family favourite'));
    expect(_items(draft), [
      '## FOR THE CRUST',
      '1 1/4 cups all-purpose flour',
      '1/2 cup cold butter, cubed',
      '3-4 tbsp ice water',
      '## FOR THE FILLING',
      '6 apples, peeled and sliced',
      '1/3 cup sugar',
      '1 tsp cinnamon',
    ]);
    expect(draft.steps, hasLength(3));
    final converted = MetricConversion.apply(draft);
    expect(_items(converted), [
      '## FOR THE CRUST',
      '150 g all-purpose flour',
      '115 g cold butter, cubed',
      '3–4 EL ice water',
      '## FOR THE FILLING',
      '6 apples, peeled and sliced',
      '65 g sugar',
      '1 TL cinnamon',
    ]);
    expect(
      converted.steps[1],
      'Roll out the dough and line a 9-inch (23 cm) pie dish.',
    );
  });

  test('deutsches Rezept: Sprache Deutsch, Umrechnung ändert nichts', () {
    final draft = RecipeTextParser.parse('''
Pfannkuchen
Für 4 Personen
Zutaten
250 g Mehl
500 ml Milch
3 Eier
1 Prise Salz
Zubereitung
1. Alles verrühren und 10 Min. quellen lassen.
2. Im heißen Fett bei 180 °C goldbraun backen.
''');
    expect(draft.language, RecipeLanguage.german);
    expect(MetricConversion.changes(draft), isFalse);
    expect(_items(MetricConversion.apply(draft)), _items(draft));
  });
}
