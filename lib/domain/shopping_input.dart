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

  // Trennt Artikel: Komma (nicht in „1,5“), Semikolon, Zeilenumbruch, „&“
  // sowie die Wörter „und“ und „sowie“.
  static final RegExp _separators = RegExp(
    r'(?<!\d),|,(?!\d)|;|\n|&|\s+(?:und|sowie)\s+',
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
    for (final part in text.split(_separators))
      if (_clean(part) case final item when item.isNotEmpty) item,
  ];

  /// Zerlegt einen gesprochenen Satz in Artikel mit Menge und Einheit.
  /// Zahlwörter werden zu Ziffern („zwei Liter Milch“ → 2 l Milch), der
  /// Name beginnt immer mit einem Großbuchstaben.
  static List<ShoppingEntry> parseSpoken(String text) => [
    for (final item in split(text)) _capitalized(parse(_withDigits(item))),
  ];

  static String _clean(String part) => part
      .trim()
      .replaceFirst(RegExp(r'[.!?]+$'), '')
      .trim()
      .replaceFirst(_leadingFillers, '')
      .trim();

  static String _withDigits(String item) {
    final words = item.split(RegExp(r'\s+'));
    if (words.length < 2) return item;
    final number = _numberWords[words.first.toLowerCase()];
    if (number == null) return item;
    return [number, ...words.skip(1)].join(' ');
  }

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
