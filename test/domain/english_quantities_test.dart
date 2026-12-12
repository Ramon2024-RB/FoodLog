import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/domain/english_quantities.dart';

void main() {
  group('Zerlegen', () {
    test('Brüche, gemischte Brüche und Unicode-Brüche', () {
      for (final (text, value) in [
        ('1/2 cup milk', 0.5),
        ('½ cup milk', 0.5),
        ('1 1/2 cups milk', 1.5),
        ('1½ cups milk', 1.5),
        ('1 ½ cups milk', 1.5),
        ('1-1/2 cups milk', 1.5),
        ('1 and 1/2 cups milk', 1.5),
        ('2.5 cups milk', 2.5),
      ]) {
        final parsed = EnglishQuantities.parse(text)!;
        expect(parsed.amount.value, value, reason: text);
        expect(parsed.unit, ImperialUnit.cup, reason: text);
        expect(parsed.name, 'milk', reason: text);
      }
    });

    test('Bereiche mit Strich und mit „to“', () {
      final dash = EnglishQuantities.parse('2-3 tbsp honey')!;
      expect((dash.amount.value, dash.amount.upper), (2, 3));
      expect(dash.amountText, '2–3');
      final to = EnglishQuantities.parse('2 to 3 Tbsp honey')!;
      expect((to.amount.value, to.amount.upper), (2, 3));
      expect(to.unit, ImperialUnit.tablespoon);
    });

    test('Einheiten in allen üblichen Schreibweisen', () {
      for (final (text, unit) in [
        ('1 cup sugar', ImperialUnit.cup),
        ('2 cups sugar', ImperialUnit.cup),
        ('1 c. sugar', ImperialUnit.cup),
        ('1 tbsp oil', ImperialUnit.tablespoon),
        ('1 Tbsp oil', ImperialUnit.tablespoon),
        ('1 T oil', ImperialUnit.tablespoon),
        ('2 tablespoons oil', ImperialUnit.tablespoon),
        ('1 tsp salt', ImperialUnit.teaspoon),
        ('1 t salt', ImperialUnit.teaspoon),
        ('2 teaspoons salt', ImperialUnit.teaspoon),
        ('4 oz cheese', ImperialUnit.ounce),
        ('4 ounces cheese', ImperialUnit.ounce),
        ('8 fl oz milk', ImperialUnit.fluidOunce),
        ('8 fl. oz. milk', ImperialUnit.fluidOunce),
        ('1 lb beef', ImperialUnit.pound),
        ('2 lbs beef', ImperialUnit.pound),
        ('1 pint cream', ImperialUnit.pint),
        ('1 quart stock', ImperialUnit.quart),
        ('2 sticks butter', ImperialUnit.stick),
        ('1 pinch salt', ImperialUnit.pinch),
        ('1 dash Tabasco', ImperialUnit.dash),
        ('1 handful spinach', ImperialUnit.handful),
        ('1 can chickpeas', ImperialUnit.can),
        ('1 tin chickpeas', ImperialUnit.can),
        ('3 cloves garlic', ImperialUnit.clove),
        ('1 bunch parsley', ImperialUnit.bunch),
        ('1 package yeast', ImperialUnit.package),
      ]) {
        expect(EnglishQuantities.parse(text)?.unit, unit, reason: text);
      }
    });

    test('„a pinch of salt“ und „half a cup“ zählen als Menge', () {
      final pinch = EnglishQuantities.parse('a pinch of salt')!;
      expect(pinch.amount.value, 1);
      expect(pinch.unit, ImperialUnit.pinch);
      expect(pinch.name, 'salt');
      final half = EnglishQuantities.parse('half a cup of milk')!;
      expect(half.amount.value, 0.5);
      expect(half.name, 'milk');
      // „an onion“ ist keine Einheit.
      expect(EnglishQuantities.parse('an onion'), isNull);
    });

    test('ohne Einheit, mit Packungsgröße und mit Gramm in Klammern', () {
      final eggs = EnglishQuantities.parse('2 large eggs')!;
      expect(eggs.unit, isNull);
      expect(eggs.name, 'large eggs');
      final can = EnglishQuantities.parse('1 (14-ounce) can coconut milk')!;
      expect(can.unit, ImperialUnit.can);
      expect(can.size, '14-ounce');
      expect(can.name, 'coconut milk');
      final flour = EnglishQuantities.parse('1 cup (120g) plain flour')!;
      expect(flour.metric, (value: 120.0, unit: 'g'));
      expect(flour.name, 'plain flour');
      final butter = EnglishQuantities.parse(
        '1 stick (1/2 cup) butter, softened',
      )!;
      expect(butter.name, 'butter, softened');
    });

    test('metrische Zeilen und Zeilen ohne Menge sind keine englischen '
        'Mengen', () {
      expect(EnglishQuantities.parse('250 g flour'), isNull);
      expect(EnglishQuantities.parse('salt'), isNull);
      // „T-bone“ ist kein Esslöffel.
      expect(EnglishQuantities.parse('1 T-bone steak')?.unit, isNull);
    });
  });

  test('nachgestellte Mengen werden nach vorn gestellt', () {
    expect(EnglishQuantities.leadingForm('Flour, 2 cups'), '2 cups Flour');
    expect(EnglishQuantities.leadingForm('Sugar: ¾ cup'), '¾ cup Sugar');
    expect(EnglishQuantities.leadingForm('butter 115g'), '115 g butter');
    expect(EnglishQuantities.leadingForm('2 cups flour'), isNull);
  });

  test('Zutatenzeilen und andere Zeilen', () {
    for (final text in [
      '2 cups all-purpose flour',
      '2 large eggs',
      '1 onion, finely chopped',
      'a pinch of salt',
      'salt and pepper to taste',
      'olive oil, for frying',
      'juice of 1 lemon',
      'Flour, 2 cups',
      '3 cloves garlic, minced',
    ]) {
      expect(EnglishQuantities.looksLikeIngredient(text), isTrue, reason: text);
    }
    for (final text in [
      'Preheat the oven to 350°F.',
      'Bake for 25 minutes.',
      '350 degrees',
      '20 minutes',
      '9-inch pan',
      'Season with salt and pepper to taste.',
    ]) {
      expect(
        EnglishQuantities.looksLikeIngredient(text),
        isFalse,
        reason: text,
      );
    }
  });
}
