/// Abteilungen im Supermarkt für Einkaufsliste und Vorrat.
///
/// Die Reihenfolge der Werte entspricht dem Weg durch einen typischen Markt
/// und bestimmt die Gruppierung der Einkaufsliste.
library;

import 'shelf_life.dart';
import 'units.dart';

enum Department {
  produce('Obst & Gemüse'),
  bakery('Brot & Backwaren'),
  chilled('Kühlregal'),
  meatFish('Fleisch & Fisch'),
  frozen('Tiefkühl'),
  pantry('Vorratsschrank'),
  spicesBaking('Gewürze & Backzutaten'),
  drinks('Getränke'),
  household('Drogerie & Haushalt'),
  other('Sonstiges');

  const Department(this.label);

  /// Anzeigename in der App.
  final String label;

  /// Liest den gespeicherten Schlüssel; Unbekanntes wird zu [other].
  static Department fromKey(String? key) => Department.values.firstWhere(
    (department) => department.name == key,
    orElse: () => Department.other,
  );

  /// Frische Ware: beim Übernehmen in den Vorrat wird nach einem Datum
  /// gefragt.
  bool get isFresh =>
      this == produce || this == bakery || this == chilled || this == meatFish;

  /// Vorgeschlagene Datumsart für neue Vorratseinträge dieser Abteilung.
  DateKind get suggestedDateKind => switch (this) {
    meatFish => DateKind.useBy,
    produce || household => DateKind.none,
    _ => DateKind.bestBefore,
  };

  /// Vorgeschlagener Lagerort für neue Vorratseinträge.
  String get suggestedLocation => switch (this) {
    chilled || meatFish => 'Kühlschrank',
    frozen => 'Gefrierschrank',
    _ => 'Vorratsschrank',
  };
}

abstract final class Departments {
  // Stichwörter in vereinfachter Schreibweise (siehe Units.simplify). Es
  // gewinnt das längste passende Stichwort, damit z. B. „Kokosmilch“ im
  // Vorratsschrank landet und nicht wegen „milch“ im Kühlregal.
  static const Map<Department, List<String>> _keywords = {
    Department.produce: [
      'apfel',
      'aepfel',
      'banane',
      'birne',
      'zitrone',
      'limette',
      'orange',
      'mandarine',
      'traube',
      'beere',
      'kirsche',
      'pfirsich',
      'mango',
      'ananas',
      'melone',
      'kiwi',
      'avocado',
      'tomate',
      'gurke',
      'paprika',
      'zucchini',
      'aubergine',
      'karotte',
      'moehre',
      'kartoffel',
      'zwiebel',
      'schalotte',
      'knoblauch',
      'lauch',
      'porree',
      'sellerie',
      'brokkoli',
      'blumenkohl',
      'kohl',
      'spinat',
      'salat',
      'rucola',
      'champignon',
      'pilz',
      'ingwer',
      'petersilie',
      'schnittlauch',
      'basilikum',
      'koriander',
      'dill',
      'minze',
      'radieschen',
      'rote bete',
      'kuerbis',
      'spargel',
      'fenchel',
      'maiskolben',
      'suesskartoffel',
      'chili',
      'pastinake',
      'kohlrabi',
      'gruene bohnen',
      'zuckererbsen',
      'clementine',
    ],
    Department.bakery: [
      'brot',
      'broetchen',
      'baguette',
      'toast',
      'brezel',
      'croissant',
      'knaeckebrot',
      'semmel',
      'ciabatta',
      'fladenbrot',
      'wrap',
      'tortilla',
    ],
    Department.chilled: [
      'milch',
      'butter',
      'sahne',
      'schmand',
      'quark',
      'joghurt',
      'kaese',
      'mozzarella',
      'parmesan',
      'feta',
      'frischkaese',
      'ricotta',
      'mascarpone',
      'creme fraiche',
      'ei',
      'eier',
      'eigelb',
      'eiweiss',
      'buttermilch',
      'kefir',
      'margarine',
      'hefe',
      'frischhefe',
      'tofu',
      'pudding',
      'blaetterteig',
      'pizzateig',
      'gnocchi',
      'saure sahne',
      'schmelzkaese',
      'gouda',
      'emmentaler',
      'skyr',
      'sauerrahm',
    ],
    Department.meatFish: [
      'fleisch',
      'hack',
      'hackfleisch',
      'faschiert',
      'rind',
      'schwein',
      'haehnchen',
      'huehnchen',
      'huhn',
      'pute',
      'truthahn',
      'lamm',
      'wurst',
      'schinken',
      'speck',
      'salami',
      'bacon',
      'lachs',
      'entenbrust',
      'fisch',
      'forelle',
      'kabeljau',
      'garnele',
      'shrimps',
      'filet',
      'schnitzel',
      'gulasch',
      'bratwurst',
      'kassler',
    ],
    Department.frozen: [
      'tk',
      'tiefkuehl',
      'tiefgekuehlt',
      'gefroren',
      'eiscreme',
      'speiseeis',
      'pommes',
      'fischstaebchen',
    ],
    Department.pantry: [
      'nudel',
      'nudeln',
      'pasta',
      'spaghetti',
      'penne',
      'fusilli',
      'reis',
      'linse',
      'kichererbse',
      'dose',
      'konserve',
      'passierte tomaten',
      'stueckige tomaten',
      'tomatenmark',
      'kokosmilch',
      'bruehe',
      'fond',
      'oel',
      'olivenoel',
      'rapsoel',
      'essig',
      'senf',
      'ketchup',
      'mayonnaise',
      'honig',
      'marmelade',
      'konfituere',
      'nutella',
      'erdnussbutter',
      'haferflocken',
      'muesli',
      'cornflakes',
      'couscous',
      'bulgur',
      'quinoa',
      'polenta',
      'gries',
      'griess',
      'nuss',
      'nuesse',
      'mandel',
      'walnuss',
      'haselnuss',
      'rosine',
      'thunfisch',
      'mais',
      'oliven',
      'sojasauce',
      'kaffee',
      'tee',
      'kakao',
      'schokolade',
      'kekse',
      'chips',
      'zwieback',
      'sauce',
      'pesto',
      'pfefferminztee',
      'kraeutertee',
    ],
    Department.spicesBaking: [
      'salz',
      'pfeffer',
      'paprikapulver',
      'paprika edelsuess',
      'curry',
      'kurkuma',
      'kreuzkuemmel',
      'kuemmel',
      'zimt',
      'muskat',
      'oregano',
      'thymian',
      'rosmarin',
      'lorbeer',
      'chiliflocken',
      'gewuerz',
      'mehl',
      'weizenmehl',
      'dinkelmehl',
      'zucker',
      'puderzucker',
      'vanillezucker',
      'vanille',
      'backpulver',
      'natron',
      'trockenhefe',
      'speisestaerke',
      'staerke',
      'gelatine',
      'kuvertuere',
      'streusel',
      'backkakao',
      'oblaten',
      'marzipan',
      'muskatnuss',
      'nelken',
      'sesam',
    ],
    Department.drinks: [
      'wasser',
      'mineralwasser',
      'sprudel',
      'saft',
      'limonade',
      'cola',
      'bier',
      'wein',
      'sekt',
      'schorle',
      'eistee',
      'sirup',
      'hafermilch',
      'sojamilch',
      'mandelmilch',
    ],
    Department.household: [
      'spuelmittel',
      'waschmittel',
      'toilettenpapier',
      'klopapier',
      'kuechenrolle',
      'kuechenpapier',
      'muellbeutel',
      'zahnpasta',
      'shampoo',
      'duschgel',
      'seife',
      'deo',
      'schwamm',
      'alufolie',
      'frischhaltefolie',
      'backpapier',
      'taschentuecher',
      'tabs',
      'reiniger',
      'windeln',
      'gefrierbeutel',
    ],
  };

  /// Schlägt anhand von Stichwörtern eine Abteilung vor oder liefert `null`,
  /// wenn kein Stichwort passt.
  static Department? suggest(String name) {
    final text = ' ${Units.simplify(name)} ';
    if (text.trim().isEmpty) return null;
    Department? best;
    var bestLength = 0;
    for (final entry in _keywords.entries) {
      for (final keyword in entry.value) {
        if (keyword.length <= bestLength) continue;
        if (_contains(text, keyword)) {
          best = entry.key;
          bestLength = keyword.length;
        }
      }
    }
    return best;
  }

  // Kurze Stichwörter (bis 3 Zeichen wie „ei“, „öl“, „tk“) müssen am
  // Wortende stehen, damit „Reis“ nicht wegen „ei“ im Kühlregal landet;
  // „Rapsöl“ oder „Pfefferminztee“ passen trotzdem, weil im Deutschen das
  // Grundwort am Ende steht. Längere Stichwörter dürfen irgendwo im Wort
  // vorkommen („Vollkornbrot“).
  static bool _contains(String paddedText, String keyword) {
    if (keyword.length <= 3) return paddedText.contains('$keyword ');
    return paddedText.contains(keyword);
  }

  /// Ordnet die Kategorien der Versionen bis 0.9 einer Abteilung zu.
  static Department fromLegacyCategory(String category) => switch (category) {
    'Obst & Gemüse' => Department.produce,
    'Milchprodukte & Eier' => Department.chilled,
    'Brot & Getreide' => Department.bakery,
    'Fleisch & Fisch' => Department.meatFish,
    'Konserven & Gläser' => Department.pantry,
    'Gewürze & Backen' => Department.spicesBaking,
    'Getränke' => Department.drinks,
    'Tiefkühlkost' => Department.frozen,
    _ => Department.other,
  };
}
