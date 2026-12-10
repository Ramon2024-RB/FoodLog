/// Vergleichsschlüssel für Zutatennamen.
///
/// Rezept, Vorrat und Einkaufsliste nennen dieselbe Zutat oft verschieden
/// („2 große rote Zwiebeln“, „Zwiebel“, „Gemüsezwiebeln“). Der Schlüssel
/// entfernt Mengenzusätze und Eigenschaftswörter, vereinheitlicht Plural-
/// formen und bildet Synonyme auf einen gemeinsamen Begriff ab.
///
/// Der Schlüssel wird nie angezeigt. Er muss nicht grammatisch richtig sein,
/// sondern nur für beide Seiten eines Vergleichs gleich gebildet werden.
library;

import 'units.dart';

abstract final class IngredientNames {
  /// Synonymgruppen: Schlüssel = gemeinsamer Begriff, Werte = Schreibweisen.
  /// Einträge in lesbarer Form; Plural und Eigenschaftswörter werden beim
  /// Aufbau der Tabelle genauso behandelt wie die Eingaben.
  static const Map<String, List<String>> _synonymGroups = {
    'Hackfleisch': [
      'Hack',
      'Faschiertes',
      'Faschierte',
      'Rinderhack',
      'Rinderhackfleisch',
      'Schweinehack',
      'Schweinehackfleisch',
      'Gemischtes Hack',
      'Gemischtes Hackfleisch',
      'Hackfleisch gemischt',
      'Hack gemischt',
      'Hackepeter',
    ],
    'Sahne': [
      'Schlagsahne',
      'Süße Sahne',
      'Schlagrahm',
      'Rahm',
      'Kochsahne',
      'Obers',
      'Schlagobers',
    ],
    'Saure Sahne': ['Sauerrahm'],
    'Lauch': ['Porree', 'Porreestange', 'Lauchstange', 'Lauchstangen'],
    'Paprika': ['Paprikaschote', 'Gemüsepaprika', 'Spitzpaprika'],
    'Paprikapulver': ['Paprika edelsüß', 'Paprika rosenscharf'],
    'Frühlingszwiebel': ['Lauchzwiebel', 'Frühlingslauch', 'Jungzwiebel'],
    'Champignon': ['Pilz', 'Egerling', 'Speisepilz'],
    // „Type 405/550“ entfällt schon als Füllwort und Zahl.
    'Mehl': ['Weizenmehl', 'Auszugsmehl'],
    'Ei': ['Eigelb', 'Eiweiß', 'Eidotter', 'Eiklar', 'Hühnerei', 'Dotter'],
    'Hefe': ['Frischhefe', 'Trockenhefe', 'Backhefe', 'Germ'],
    'Puderzucker': ['Staubzucker'],
    'Zucker': ['Kristallzucker', 'Haushaltszucker', 'Feinzucker'],
    'Öl': [
      'Olivenöl',
      'Rapsöl',
      'Sonnenblumenöl',
      'Pflanzenöl',
      'Speiseöl',
      'Bratöl',
      'Neutrales Öl',
    ],
    'Butter': ['Süßrahmbutter', 'Markenbutter', 'Sauerrahmbutter'],
    'Milch': ['Vollmilch', 'Frischmilch', 'H-Milch', 'Fettarme Milch'],
    'Karotte': ['Möhre', 'Mohrrübe', 'Rüebli'],
    'Kartoffel': ['Erdapfel', 'Erdäpfel'],
    'Tomate': ['Paradeiser', 'Strauchtomate', 'Rispentomate'],
    'Knoblauch': ['Knoblauchzehe', 'Knoblauchknolle'],
    'Zwiebel': ['Gemüsezwiebel', 'Speisezwiebel', 'Haushaltszwiebel'],
    'Quark': ['Magerquark', 'Speisequark', 'Topfen'],
    'Wasser': ['Leitungswasser'],
    'Salz': ['Speisesalz', 'Meersalz', 'Jodsalz', 'Tafelsalz'],
    'Speck': ['Bacon', 'Speckwürfel', 'Frühstücksspeck'],
    'Hähnchenbrust': [
      'Hühnerbrust',
      'Hähnchenbrustfilet',
      'Hühnchenbrust',
      'Hühnerbrustfilet',
    ],
    'Speisestärke': ['Stärke', 'Maisstärke'],
    'Nudel': ['Pasta'],
    'Brühe': ['Gemüsebrühe', 'Gemüsefond'],
    'Reis': ['Langkornreis'],
  };

  // Eigenschaftswörter (als Stamm). Erkannt werden der Stamm und die
  // Formen mit -e, -er, -es, -en, -em – auch mitten im Namen.
  static const Set<String> _adjectiveStems = {
    'rot',
    'gruen',
    'gelb',
    'schwarz',
    'braun',
    'gross',
    'klein',
    'mittel',
    'mittelgross',
    'mittler',
    'weich',
    'kalt',
    'warm',
    'lauwarm',
    'heiss',
    'zimmerwarm',
    'zerlassen',
    'geschmolzen',
    'frisch',
    'gehackt',
    'gewuerfelt',
    'gerieben',
    'geschnitten',
    'gemahlen',
    'fein',
    'grob',
    'reif',
    'gekocht',
    'hartgekocht',
    'geschaelt',
    'entkernt',
    'halbiert',
    'geviertelt',
    'gepresst',
    'gestrichen',
    'gehaeuft',
    'ganz',
    'bio',
    'festkochend',
    'mehligkochend',
    'vorwiegend',
    'zart',
    'jung',
    'abgetropft',
    'aufgetaut',
    'tiefgekuehlt',
    'ungesalzen',
    'gesalzen',
    'blanchiert',
    'geputzt',
    'gewaschen',
    'gestiftelt',
    'gehobelt',
    'geraspelt',
    'zerdrueckt',
    'zerkleinert',
    'tk',
    'neutral',
  };

  // Füllwörter ohne Bedeutung für den Vergleich.
  static const Set<String> _fillers = {
    'etwas',
    'ca',
    'circa',
    'evtl',
    'eventuell',
    'optional',
    'gr',
    'groesse',
    'type',
    'typ',
    'xl',
    'und',
    'oder',
    'stueck',
    'stk',
  };

  // Wendungen, die keine Zutat bezeichnen („Pfeffer aus der Mühle“).
  static final RegExp _phrases = RegExp(
    r'\b(?:nach (?:geschmack|belieben|bedarf)|zum (?:bestreuen|braten|anbraten|einfetten|garnieren|bestaeuben|frittieren|servieren)|fuer die form|aus der muehle|frisch gemahlen|n b)\b',
  );

  // Unregelmäßige Plurale, die die allgemeinen Regeln nicht treffen.
  static const Map<String, String> _irregular = {
    'eier': 'ei',
    'aepfel': 'apfel',
    'nuesse': 'nuss',
    'walnuesse': 'walnuss',
    'haselnuesse': 'haselnuss',
    'erdnuesse': 'erdnuss',
    'blaetter': 'blatt',
    'lorbeerblaetter': 'lorbeerblatt',
    'kraeuter': 'kraut',
    'huehner': 'huhn',
    'erdaepfel': 'erdapfel',
  };

  static Map<String, String>? _synonymTable;

  static Map<String, String> get _synonyms => _synonymTable ??= {
    for (final group in _synonymGroups.entries) ...{
      _baseKey(group.key): _baseKey(group.key),
      for (final word in group.value) _baseKey(word): _baseKey(group.key),
    },
  };

  /// Vergleichsschlüssel einer Zutat.
  static String key(String input) {
    final base = _baseKey(input);
    if (base.isEmpty) return base;
    final synonym = _synonyms[base];
    if (synonym != null) return synonym;
    return base;
  }

  /// `true`, wenn beide Namen dieselbe Zutat bezeichnen.
  static bool same(String a, String b) {
    final first = key(a);
    return first.isNotEmpty && first == key(b);
  }

  static String _baseKey(String input) {
    var text = input
        .replaceAll(RegExp(r'\([^)]*\)'), ' ')
        .replaceAll(RegExp(r',.*$'), '');
    text = Units.simplify(text).replaceAll(_phrases, ' ');
    final tokens = text
        .split(' ')
        .where((token) => token.isNotEmpty)
        .where((token) => token.length > 1)
        .where((token) => !RegExp(r'^\d+$').hasMatch(token))
        .where((token) => !_fillers.contains(token))
        .where((token) => !_isAdjective(token))
        .map(_singular)
        .toList();
    return tokens.join(' ');
  }

  static bool _isAdjective(String token) {
    if (_adjectiveStems.contains(token)) return true;
    for (final ending in const ['e', 'er', 'es', 'en', 'em']) {
      if (token.length > ending.length &&
          token.endsWith(ending) &&
          _adjectiveStems.contains(
            token.substring(0, token.length - ending.length),
          )) {
        return true;
      }
    }
    return false;
  }

  /// Vereinheitlicht Singular und Plural, indem typische Endungen entfernt
  /// werden: „Tomaten“ und „Tomate“ werden beide zu „tomat“, „Zwiebeln“ und
  /// „Zwiebel“ zu „zwiebel“, „Champignons“ zu „champignon“.
  static String _singular(String token) {
    var word = _irregular[token] ?? token;
    if (word.length <= 4) return word;
    if (word.endsWith('s') && !word.endsWith('ss')) {
      word = word.substring(0, word.length - 1);
    }
    if (word.length > 4 &&
        (word.endsWith('en') || word.endsWith('ln') || word.endsWith('rn'))) {
      word = word.substring(0, word.length - 1);
    }
    if (word.length > 4 && word.endsWith('e')) {
      word = word.substring(0, word.length - 1);
    }
    return word;
  }
}
