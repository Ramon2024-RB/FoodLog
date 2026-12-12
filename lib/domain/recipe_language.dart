/// Sprache eines übernommenen Rezepttexts.
///
/// Die Texterkennung liest deutsche und englische Kochbücher. Die Sprache
/// entscheidet, ob englische Einheiten umgerechnet werden, und erlaubt eine
/// spätere Übersetzung des Entwurfs. Erkannt wird sie an häufigen Wörtern
/// beider Sprachen; das ist für Rezepte zuverlässig genug und braucht keine
/// Systemdienste.
library;

/// Sprache eines Rezepttexts.
enum RecipeLanguage {
  german('de'),
  english('en');

  const RecipeLanguage(this.code);

  /// Sprachcode nach BCP 47 („de“, „en“).
  final String code;
}

abstract final class RecipeLanguages {
  // Häufige Funktionswörter und typische Rezeptwörter, die in der jeweils
  // anderen Sprache nicht vorkommen. Wörter wie „in“ oder „mit“ ähnlicher
  // Schreibweise zählen nicht, weil sie in beiden Sprachen stehen.
  static const Set<String> _english = {
    'the',
    'and',
    'with',
    'of',
    'to',
    'into',
    'until',
    'for',
    'or',
    'a',
    'an',
    'add',
    'stir',
    'bake',
    'mix',
    'serve',
    'serves',
    'makes',
    'heat',
    'oven',
    'bowl',
    'pan',
    'large',
    'small',
    'chopped',
    'minced',
    'sliced',
    'cup',
    'cups',
    'tbsp',
    'tsp',
    'tablespoon',
    'tablespoons',
    'teaspoon',
    'teaspoons',
    'oz',
    'lb',
    'ingredients',
    'method',
    'directions',
    'instructions',
    'minutes',
    'salt',
    'pepper',
    'sugar',
    'flour',
    'butter',
    'eggs',
    'taste',
  };

  static const Set<String> _german = {
    'der',
    'die',
    'das',
    'und',
    'mit',
    'den',
    'dem',
    'ein',
    'eine',
    'einen',
    'für',
    'bis',
    'auf',
    'oder',
    'nicht',
    'ist',
    'etwas',
    'zugeben',
    'geben',
    'lassen',
    'backen',
    'kochen',
    'schneiden',
    'ofen',
    'schüssel',
    'pfanne',
    'topf',
    'el',
    'tl',
    'zutaten',
    'zubereitung',
    'personen',
    'portionen',
    'minuten',
    'min',
    'salz',
    'pfeffer',
    'zucker',
    'mehl',
    'eier',
    'prise',
  };

  /// Sprache von [text]: Englisch, wenn englische Wörter deutlich
  /// überwiegen, sonst Deutsch. Umlaute und „ß“ sprechen für Deutsch.
  static RecipeLanguage detect(String text) {
    var english = 0;
    var german = 0;
    for (final match in RegExp(
      r'[\p{L}]+',
      unicode: true,
    ).allMatches(text.toLowerCase())) {
      final word = match[0]!;
      if (_english.contains(word)) english++;
      if (_german.contains(word)) german++;
      if (RegExp('[äöüß]').hasMatch(word)) german++;
    }
    // Im Zweifel Deutsch: Deutsche Rezepte bleiben dann unverändert.
    return english >= 3 && english > german * 2
        ? RecipeLanguage.english
        : RecipeLanguage.german;
  }
}
