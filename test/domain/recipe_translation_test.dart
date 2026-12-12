import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/domain/recipe_translation.dart';

void main() {
  group('RecipeTranslation.splitIngredient', () {
    void expectSplit(String text, String amount, String name) {
      final parts = RecipeTranslation.splitIngredient(text);
      expect((parts.amount, parts.name), (amount, name), reason: text);
    }

    test('metrische Mengen bleiben, nur der Name wird übersetzt', () {
      expectSplit('250 g all-purpose flour', '250 g ', 'all-purpose flour');
      expectSplit('250g butter', '250g ', 'butter');
      expectSplit('300 ml buttermilk', '300 ml ', 'buttermilk');
      expectSplit('1,5 kg potatoes', '1,5 kg ', 'potatoes');
      expectSplit('2 EL sugar', '2 EL ', 'sugar');
      expectSplit(
        '1 Dose (je 400 g) chopped tomatoes',
        '1 Dose (je 400 g) ',
        'chopped tomatoes',
      );
    });

    test('englische Mengen, Brüche und Bereiche', () {
      expectSplit(
        '1 1/2 cups all-purpose flour',
        '1 1/2 cups ',
        'all-purpose flour',
      );
      expectSplit('½ cup milk', '½ cup ', 'milk');
      expectSplit(
        '2 to 3 cloves garlic, minced',
        '2 to 3 cloves ',
        'garlic, minced',
      );
      expectSplit('2–3 large eggs', '2–3 ', 'large eggs');
      expectSplit(
        '1 (14-ounce) can coconut milk',
        '1 (14-ounce) can ',
        'coconut milk',
      );
      expectSplit('1 cup (120 g) flour', '1 cup (120 g) ', 'flour');
      expectSplit('a pinch of salt', 'a pinch of ', 'salt');
      expectSplit('2 oz. dark chocolate', '2 oz. ', 'dark chocolate');
    });

    test('englische Löffelmaße heißen EL und TL', () {
      expectSplit('2 tbsp sugar', '2 EL ', 'sugar');
      expectSplit('1 Tbsp. olive oil', '1 EL ', 'olive oil');
      expectSplit('3 tablespoons butter', '3 EL ', 'butter');
      expectSplit('1/2 tsp baking soda', '1/2 TL ', 'baking soda');
      expectSplit('2 teaspoons vanilla', '2 TL ', 'vanilla');
      expectSplit('1 T honey', '1 EL ', 'honey');
      expectSplit('1 t salt', '1 TL ', 'salt');
    });

    test('Zeilen ohne Menge sind ganz Name', () {
      expectSplit('salt and pepper to taste', '', 'salt and pepper to taste');
      expectSplit('a large onion', '', 'a large onion');
      expectSplit('2 tomatoes', '2 ', 'tomatoes');
      expectSplit('10-inch tortillas', '', '10-inch tortillas');
      expectSplit('  butter  ', '', 'butter');
    });

    test('join setzt die Zeile mit dem übersetzten Namen zusammen', () {
      final parts = RecipeTranslation.splitIngredient('2 tbsp sugar');
      expect(parts.join(' Zucker '), '2 EL Zucker');
      expect(parts.join(''), '2 EL');
      expect(RecipeTranslation.splitIngredient('salt').join('Salz'), 'Salz');
    });
  });

  group('TranslationBatch', () {
    test('ohne Doppelte und ohne Texte ohne Buchstaben', () {
      final batch = TranslationBatch()
        ..add('Whisk well.')
        ..add(' Whisk well. ')
        ..add('1/2 – 3')
        ..add('')
        ..addIngredient('1 1/2 cups all-purpose flour')
        ..addIngredient('180 g all-purpose flour')
        ..addIngredient('2 tbsp sugar');
      expect(batch.texts, ['Whisk well.', 'all-purpose flour', 'sugar']);
    });

    test('ordnet Übersetzungen zu, Mengen bleiben unverändert', () {
      final batch = TranslationBatch()
        ..addIngredient('1 1/2 cups all-purpose flour')
        ..add('Bake at 175 °C.');
      expect(batch.resolve(['Weizenmehl', 'Bei 175 °C backen.']), isTrue);
      expect(
        batch.translateIngredient('1 1/2 cups all-purpose flour'),
        '1 1/2 cups Weizenmehl',
      );
      expect(
        batch.translateIngredient('180 g all-purpose flour'),
        '180 g Weizenmehl',
      );
      expect(batch.translate('Bake at 175 °C.'), 'Bei 175 °C backen.');
      // Unbekannte Texte und Texte ohne Buchstaben bleiben.
      expect(batch.translate('1/2 – 3'), '1/2 – 3');
      expect(batch.translateIngredient('2 tbsp milk'), '2 EL milk');
    });

    test('falsche Anzahl Ergebnisse wird abgelehnt', () {
      final batch = TranslationBatch()
        ..add('Whisk well.')
        ..add('Serve warm.');
      expect(batch.resolve(['Gut verquirlen.']), isFalse);
      expect(batch.translate('Whisk well.'), 'Whisk well.');
    });

    test('leere Übersetzung behält den Ausgangstext', () {
      final batch = TranslationBatch()..add('Serve warm.');
      expect(batch.resolve(['  ']), isTrue);
      expect(batch.translate('Serve warm.'), 'Serve warm.');
    });
  });
}
