import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/domain/metric_conversion.dart';
import 'package:foodlog/domain/recipe_language.dart';
import 'package:foodlog/domain/recipe_text_parser.dart';

String? _convert(String text) => MetricConversion.ingredient(text);

void main() {
  group('Zutaten', () {
    test('Tassen trockener Zutaten werden Gramm (Dichtetabelle)', () {
      expect(_convert('1 cup all-purpose flour'), '120 g all-purpose flour');
      expect(_convert('2 1/4 cups flour'), '270 g flour');
      expect(_convert('1 cup sugar'), '200 g sugar');
      expect(
        _convert('3/4 cup packed brown sugar'),
        '160 g packed brown sugar',
      );
      expect(_convert('1 cup powdered sugar'), '115 g powdered sugar');
      expect(_convert('1/2 cup butter, softened'), '115 g butter, softened');
      expect(_convert('1 cup long-grain rice'), '185 g long-grain rice');
      expect(_convert('2 cups rolled oats'), '180 g rolled oats');
      expect(_convert('1/2 cup cocoa powder'), '40 g cocoa powder');
      expect(_convert('1 cup almond flour'), '95 g almond flour');
      expect(_convert('1/4 cup honey'), '85 g honey');
      expect(_convert('1 cup chocolate chips'), '170 g chocolate chips');
    });

    test('Tassen von Flüssigkeiten und Unbekanntem werden Milliliter', () {
      expect(_convert('1 cup milk'), '240 ml milk');
      expect(_convert('½ c. whole milk'), '120 ml whole milk');
      expect(_convert('1/3 cup vegetable oil'), '80 ml vegetable oil');
      expect(_convert('3/4 cup heavy cream'), '180 ml heavy cream');
      expect(_convert('2 cups water'), '480 ml water');
      expect(_convert('1 cup buttermilk'), '240 ml buttermilk');
      expect(_convert('1 cup fresh basil leaves'), '240 ml fresh basil leaves');
      expect(_convert('5 cups chicken stock'), '1,2 l chicken stock');
    });

    test('Gewichte und Flüssigmaße', () {
      expect(_convert('8 oz cream cheese'), '225 g cream cheese');
      expect(_convert('1 oz dark chocolate'), '30 g dark chocolate');
      expect(_convert('8 oz milk'), '240 ml milk');
      expect(_convert('4 fl oz orange juice'), '120 ml orange juice');
      expect(_convert('1 lb ground beef'), '455 g ground beef');
      expect(_convert('1 1/2 lb potatoes'), '680 g potatoes');
      expect(_convert('3 lbs chicken thighs'), '1,35 kg chicken thighs');
      expect(_convert('1 pint heavy cream'), '470 ml heavy cream');
      expect(_convert('1 quart chicken stock'), '950 ml chicken stock');
    });

    test('Butterstücke: 1 stick = 113 g, gerundet', () {
      expect(_convert('1 stick butter, melted'), '115 g butter, melted');
      expect(_convert('2 sticks unsalted butter'), '225 g unsalted butter');
      expect(
        _convert('1 cup (2 sticks) unsalted butter'),
        '225 g unsalted butter',
      );
      // Zimtstangen sind keine Butter.
      expect(_convert('1 cinnamon stick'), isNull);
      expect(_convert('2 sticks cinnamon'), isNull);
    });

    test('Löffel bleiben Löffelmaße, Zähleinheiten werden deutsch', () {
      expect(_convert('1 tbsp olive oil'), '1 EL olive oil');
      expect(_convert('2 Tbsp sugar'), '2 EL sugar');
      expect(_convert('1 T butter'), '1 EL butter');
      expect(_convert('1/2 tsp salt'), '1/2 TL salt');
      expect(_convert('1 t vanilla extract'), '1 TL vanilla extract');
      expect(_convert('2 to 3 Tbsp chili powder'), '2–3 EL chili powder');
      expect(_convert('a pinch of salt'), '1 Prise salt');
      expect(_convert('2 pinches nutmeg'), '2 Prisen nutmeg');
      expect(_convert('a dash of Tabasco'), '1 Spritzer Tabasco');
      expect(_convert('a handful of spinach'), '1 Handvoll spinach');
      expect(_convert('3 cloves garlic, minced'), '3 Zehen garlic, minced');
      expect(_convert('1 clove garlic'), '1 Zehe garlic');
      expect(_convert('1 bunch cilantro'), '1 Bund cilantro');
    });

    test('Dosen mit Größe in Klammern', () {
      expect(
        _convert('1 (14-ounce) can coconut milk'),
        '1 Dose (395 g) coconut milk',
      );
      expect(
        _convert('2 (15 oz) cans black beans, drained'),
        '2 Dosen (je 425 g) black beans, drained',
      );
      expect(_convert('1 (400g) tin tomatoes'), '1 Dose (400 g) tomatoes');
    });

    test('Bereiche werden an beiden Grenzen umgerechnet', () {
      expect(_convert('2-3 cups milk'), '480–720 ml milk');
      expect(_convert('1 to 2 cups flour'), '120–240 g flour');
    });

    test('Gramm in Klammern hat Vorrang vor der Dichtetabelle', () {
      expect(_convert('1 cup (125g) plain flour'), '125 g plain flour');
      expect(_convert('1 cup plain flour (125 g)'), '125 g plain flour');
    });

    test('metrische, freie und unbekannte Mengen bleiben unverändert', () {
      for (final text in [
        '225g caster sugar',
        '250 ml milk',
        '2 large eggs',
        'salt and pepper to taste',
        'zest of 1 lemon',
        'olive oil, for frying',
      ]) {
        expect(_convert(text), isNull, reason: text);
      }
    });

    test('Zoll in Zutaten wird ergänzt', () {
      expect(
        _convert('1-inch piece fresh ginger'),
        '1-inch (2,5 cm) piece fresh ginger',
      );
    });
  });

  group('Text', () {
    test('Fahrenheit wird Celsius, auf 5 °C gerundet', () {
      expect(
        MetricConversion.inText('Preheat the oven to 350°F.'),
        'Preheat the oven to 175 °C.',
      );
      expect(MetricConversion.inText('Bake at 375 °F'), 'Bake at 190 °C');
      expect(MetricConversion.inText('Heat to 400 F.'), 'Heat to 205 °C.');
      expect(
        MetricConversion.inText('Preheat oven to 425 degrees F.'),
        'Preheat oven to 220 °C.',
      );
      expect(
        MetricConversion.inText('Preheat the oven to 450 degrees.'),
        'Preheat the oven to 230 °C.',
      );
      expect(
        MetricConversion.inText('Bake at 325–350°F.'),
        'Bake at 165–175 °C.',
      );
    });

    test('Gasstufe wird Celsius', () {
      expect(
        MetricConversion.inText('Heat the oven to gas mark 4.'),
        'Heat the oven to 180 °C.',
      );
      expect(MetricConversion.inText('Gas mark 6'), '200 °C');
    });

    test('mit Celsius-Angabe bleiben Temperaturen stehen (britisch)', () {
      expect(
        MetricConversion.inText('Heat the oven to 180°C/160°C fan/gas mark 4.'),
        isNull,
      );
      expect(MetricConversion.inText('Bake at 200°C (400°F).'), isNull);
    });

    test('Formgrößen in Zoll bekommen Zentimeter dazu', () {
      expect(
        MetricConversion.inText('Grease a 9-inch round cake pan.'),
        'Grease a 9-inch (23 cm) round cake pan.',
      );
      expect(
        MetricConversion.inText('Pour into a 9x13-inch baking dish.'),
        'Pour into a 9x13-inch (23 x 33 cm) baking dish.',
      );
      expect(
        MetricConversion.inText('Use an 8 inch square tin.'),
        'Use an 8 inch (20 cm) square tin.',
      );
      expect(
        MetricConversion.inText('Cut into 1/2-inch cubes.'),
        'Cut into 1/2-inch (1,5 cm) cubes.',
      );
    });

    test('Text ohne Umrechnung ergibt null', () {
      expect(MetricConversion.inText('Stir well and serve.'), isNull);
      expect(MetricConversion.inText('Bake for 20 minutes.'), isNull);
      expect(MetricConversion.inText('Simmer at 90 degrees.'), isNull);
    });
  });

  group('Entwurf', () {
    const english = RecipeDraft(
      title: 'Pancakes',
      ingredients: [
        IngredientEntry.heading('For the batter'),
        IngredientEntry.item('1 cup flour'),
        IngredientEntry.item('2 eggs'),
      ],
      steps: ['Heat the oven to 200°F to keep the pancakes warm.'],
      notes: 'Use a 10-inch pan.',
      language: RecipeLanguage.english,
    );

    test('englischer Entwurf wird umgerechnet', () {
      expect(MetricConversion.changes(english), isTrue);
      final converted = MetricConversion.apply(english);
      expect(
        [for (final entry in converted.ingredients) entry.text],
        ['For the batter', '120 g flour', '2 eggs'],
      );
      expect(converted.ingredients.first.isHeading, isTrue);
      expect(converted.steps, [
        'Heat the oven to 95 °C to keep the pancakes warm.',
      ]);
      expect(converted.notes, 'Use a 10-inch (25 cm) pan.');
      expect(converted.title, 'Pancakes');
      expect(converted.language, RecipeLanguage.english);
    });

    test('deutscher Entwurf bleibt unverändert, auch mit „cup“', () {
      final german = english.copyWith(language: RecipeLanguage.german);
      expect(MetricConversion.changes(german), isFalse);
      expect(identical(MetricConversion.apply(german), german), isTrue);
    });

    test('englischer Entwurf ohne US-Mengen ändert nichts', () {
      const british = RecipeDraft(
        title: 'Scones',
        ingredients: [IngredientEntry.item('225g self-raising flour')],
        steps: ['Heat the oven to 220°C/200°C fan/gas mark 7.'],
        language: RecipeLanguage.english,
      );
      expect(MetricConversion.changes(british), isFalse);
    });
  });
}
