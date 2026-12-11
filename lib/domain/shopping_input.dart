/// Eingaben für die Einkaufsliste: getippte Zeile, Spracheingabe und Siri.
///
/// Die Aufteilung gesprochener Sätze („Milch, 2 Eier und Tomaten“) ist in
/// `ios/Runner/ShoppingText.swift` für den Siri-Kurzbefehl nachgebaut. Beide
/// Seiten prüfen dieselben Beispiele (`test/domain/shopping_input_test.dart`
/// und `ios/RunnerTests/RunnerTests.swift`); Änderungen immer an beiden
/// Stellen vornehmen.
library;

import 'quantity.dart';
import 'units.dart';

/// Ein Artikel, wie er auf die Einkaufsliste übernommen wird. [quantity] 0
/// bedeutet „ohne Mengenangabe“.
typedef ShoppingEntry = ({String name, double quantity, String unit});

abstract final class ShoppingInput {
  /// Zerlegt eine getippte Zeile wie „2 l Milch“ in Menge, Einheit und Name.
  static ShoppingEntry parse(String text) {
    final line = Quantities.parseLine(text);
    final amount = line.amount;
    if (amount == null || line.name.trim().isEmpty) {
      return (name: text.trim(), quantity: 0, unit: Units.piece);
    }
    return (
      name: line.name.trim(),
      quantity: amount.maximum,
      unit: line.unit ?? Units.piece,
    );
  }

  // Trennt Artikel: Komma (nicht in „1,5“), Semikolon, Zeilenumbruch (auch
  // „\r\n“ und „\r“), „&“ sowie die Wörter „und“ und „sowie“.
  static final RegExp _separators = RegExp(
    r'(?<!\d),|,(?!\d)|;|\r\n|\r|\n|&|\s+(?:und|sowie)\s+',
    caseSensitive: false,
  );

  // Füllwörter am Anfang eines Artikels, die keine Menge angeben.
  static final RegExp _leadingFillers = RegExp(
    r'^(?:(?:ein paar|etwas|noch|bitte|auch)\s+)+',
    caseSensitive: false,
  );

  // Gesprochene Zahlwörter am Anfang eines Artikels.
  static const Map<String, String> _numberWords = {
    'ein': '1',
    'eine': '1',
    'einen': '1',
    'eins': '1',
    'zwei': '2',
    'drei': '3',
    'vier': '4',
    'fünf': '5',
    'sechs': '6',
    'sieben': '7',
    'acht': '8',
    'neun': '9',
    'zehn': '10',
    'elf': '11',
    'zwölf': '12',
    'eineinhalb': '1,5',
    'anderthalb': '1,5',
    'zweieinhalb': '2,5',
  };

  /// Teilt einen gesprochenen Satz in einzelne Artikeltexte, z. B.
  /// „Milch, 2 Eier und Tomaten“ → „Milch“, „2 Eier“, „Tomaten“.
  static List<String> split(String text) => [
    for (final part in Units.composeAccents(text).split(_separators))
      if (_clean(part) case final item when item.isNotEmpty) item,
  ];

  /// Zerlegt einen gesprochenen Satz in Artikel mit Menge und Einheit.
  /// Zahlwörter werden zu Ziffern („zwei Liter Milch“ → 2 l Milch), der
  /// Name beginnt immer mit einem Großbuchstaben.
  /// Gesprochene Mengen werden umgerechnet: „ein halbes Kilo Mehl“ →
  /// 0,5 kg, „ein Pfund Hackfleisch“ → 500 g, „ein Dutzend Eier“ → 12,
  /// „zwei bis drei Zwiebeln“ → 3 (Spanne zählt mit der größeren Menge).
  static List<ShoppingEntry> parseSpoken(String text) => [
    for (final item in split(text)) _capitalized(parse(_spokenAmount(item))),
  ];

  // Mengenwörter nach der Zahl: Faktor und Einheit, die sie ersetzen.
  static const Map<String, (double, String?)> _amountWords = {
    'pfund': (500, Units.gram),
    'dutzend': (12, null),
  };

  static const Set<String> _halfWords = {'halbe', 'halben', 'halber', 'halbes'};

  // Wandelt gesprochene Mengen am Anfang eines Artikels in Ziffern um.
  static String _spokenAmount(String item) {
    var words = item.split(RegExp(r'\s+'));
    if (words.length < 2) return item;
    // „ein halbes Kilo“, „einen halben Liter“, „halbe Gurke“
    final halfAt = _numberWords[words.first.toLowerCase()] == '1' ? 1 : 0;
    if (words.length > halfAt + 1 &&
        _halfWords.contains(words[halfAt].toLowerCase())) {
      words = ['0,5', ...words.skip(halfAt + 1)];
    } else {
      final number = _numberWords[words.first.toLowerCase()];
      if (number != null) words = [number, ...words.skip(1)];
    }
    // „zwei bis drei Zwiebeln“ → „2-3 Zwiebeln“
    if (words.length > 3 && words[1].toLowerCase() == 'bis') {
      final upper = _numberWords[words[2].toLowerCase()] ?? words[2];
      if (Quantities.parseNumber(words.first) != null &&
          Quantities.parseNumber(upper) != null) {
        words = ['${words.first}-$upper', ...words.skip(3)];
      }
    }
    // „1 Pfund Hackfleisch“ → „500 g Hackfleisch“, „1 Dutzend Eier“ → „12 Eier“
    if (words.length > 2) {
      final word = _amountWords[words[1].toLowerCase()];
      final value = Quantities.parseNumber(words.first);
      if (word != null && value != null) {
        final (factor, unit) = word;
        words = [
          Quantities.formatNumber(value * factor),
          ?unit,
          ...words.skip(2),
        ];
      }
    }
    return words.join(' ');
  }

  static String _clean(String part) => part
      .trim()
      .replaceFirst(RegExp(r'[.!?]+$'), '')
      .trim()
      .replaceFirst(_leadingFillers, '')
      .trim();

  static ShoppingEntry _capitalized(ShoppingEntry entry) {
    final name = entry.name;
    if (name.isEmpty) return entry;
    return (
      name: name[0].toUpperCase() + name.substring(1),
      quantity: entry.quantity,
      unit: entry.unit,
    );
  }
}
