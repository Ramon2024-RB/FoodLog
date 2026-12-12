import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/domain/recipe_language.dart';

// Alle Rezepttexte sind für die Tests erfunden.

void main() {
  test('englisches Kochbuchrezept wird als Englisch erkannt', () {
    expect(
      RecipeLanguages.detect('''
Oat and Raisin Cookies
Makes 18 cookies
Ingredients
1 cup rolled oats
1/2 cup butter, softened
Method
Mix the butter and the sugar, then stir in the oats.
'''),
      RecipeLanguage.english,
    );
  });

  test('deutsches Rezept bleibt Deutsch', () {
    expect(
      RecipeLanguages.detect('''
Haferkekse mit Rosinen
Für 18 Stück
Zutaten
100 g Haferflocken
50 g Butter
Zubereitung
Die Butter mit dem Zucker verrühren und die Haferflocken unterheben.
'''),
      RecipeLanguage.german,
    );
  });

  test('deutsches Rezept mit einzelnen englischen Wörtern bleibt Deutsch', () {
    expect(
      RecipeLanguages.detect('''
Bananenbrot (Banana Bread)
Zutaten für eine Kastenform
3 reife Bananen
200 g Mehl
Die Bananen zerdrücken und mit dem Mehl verrühren. Topping nach Belieben.
'''),
      RecipeLanguage.german,
    );
  });

  test('zu wenig Text oder leerer Text gilt als Deutsch', () {
    expect(RecipeLanguages.detect(''), RecipeLanguage.german);
    expect(RecipeLanguages.detect('Pancakes'), RecipeLanguage.german);
    expect(RecipeLanguages.detect('2 cups'), RecipeLanguage.german);
  });

  test('kurze englische Zutatenliste reicht für die Erkennung', () {
    expect(
      RecipeLanguages.detect('2 cups flour\n1 tsp salt\n3 eggs\nsalt to taste'),
      RecipeLanguage.english,
    );
  });

  test('Sprachcodes für die Übersetzung', () {
    expect(RecipeLanguage.german.code, 'de');
    expect(RecipeLanguage.english.code, 'en');
  });
}
