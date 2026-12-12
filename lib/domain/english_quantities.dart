/// Mengenangaben englischsprachiger Rezepte: „1 ½ cups flour“, „2 Tbsp
/// butter“, „a pinch of salt“, „Flour, 2 cups“.
///
/// Die Einheiten werden nur erkannt, nicht in die gemeinsamen [Units]
/// übernommen: „t“ oder „c.“ wären in Vorrat und Einkaufsliste mehrdeutig.
/// Umgerechnet wird in `metric_conversion.dart`.
library;

import 'quantity.dart';
import 'units.dart';

/// Englische Mengeneinheit.
enum ImperialUnit {
  cup,
  tablespoon,
  teaspoon,
  ounce,
  fluidOunce,
  pound,
  pint,
  quart,
  gallon,
  stick,
  pinch,
  dash,
  handful,
  can,
  clove,
  bunch,
  package,
}

/// Eine zerlegte englische Zutatenzeile.
class EnglishIngredient {
  const EnglishIngredient({
    required this.amount,
    required this.amountText,
    required this.unit,
    required this.name,
    this.size,
    this.metric,
  });

  final Amount amount;

  /// Menge in lesbarer Schreibweise („1 1/2“, „2–3“).
  final String amountText;

  /// Englische Einheit oder `null` (z. B. „2 large eggs“).
  final ImperialUnit? unit;

  /// Zutat ohne Menge, Einheit und Größenangabe.
  final String name;

  /// Größe einer Packung in Klammern („14-ounce“ bei „1 (14-ounce) can“).
  final String? size;

  /// Metrische Angabe in Klammern („1 cup (120 g) flour“) als Menge und
  /// kanonische Einheit (g oder ml).
  final ({double value, String unit})? metric;
}

abstract final class EnglishQuantities {
  static const String _amount =
      r'(?:\d+(?:[.,]\d+)?\s*[½⅓⅔¼¾⅛⅜⅝⅞]?|[½⅓⅔¼¾⅛⅜⅝⅞]|\d+\s+\d+/\d+|\d+/\d+)';

  // Einheiten ohne Rücksicht auf Groß- und Kleinschreibung. „T“ (Esslöffel)
  // und „t“ (Teelöffel) unterscheiden sich nur darin und stehen deshalb
  // getrennt.
  static final RegExp _unitWord = RegExp(
    r'^(cups?|c\.|tablespoons?|tbsps?\.?|tbs\.?|tbl\.?|teaspoons?|tsps?\.?|'
    r'fl\.?\s?oz\.?|fluid\s+ounces?|ounces?|oz\.?|pounds?|lbs?\.?|pints?|'
    r'pt\.?|quarts?|qts?\.?|gallons?|gal\.?|sticks?|pinch(?:es)?|'
    r'dash(?:es)?|handfuls?|cans?|tins?|cloves?|bunch(?:es)?|packages?|'
    r'packets?|pkgs?\.?)(?![\p{L}])',
    caseSensitive: false,
    unicode: true,
  );
  static final RegExp _unitLetter = RegExp(
    r'^([Tt]|C)\.?(?![\p{L}-])',
    unicode: true,
  );

  static ImperialUnit? _unitOf(String word) {
    final key = word.toLowerCase().replaceAll(RegExp(r'[.\s]'), '');
    if (word == 'T' || word == 'T.') return ImperialUnit.tablespoon;
    if (word == 't' || word == 't.') return ImperialUnit.teaspoon;
    if (key == 'c') return ImperialUnit.cup;
    if (key.startsWith('cup')) return ImperialUnit.cup;
    if (key.startsWith('tablespoon') || key.startsWith('tb')) {
      return ImperialUnit.tablespoon;
    }
    if (key.startsWith('teaspoon') || key.startsWith('tsp')) {
      return ImperialUnit.teaspoon;
    }
    if (key.startsWith('fl')) return ImperialUnit.fluidOunce;
    if (key.startsWith('ounce') || key == 'oz') return ImperialUnit.ounce;
    if (key.startsWith('pound') || key.startsWith('lb')) {
      return ImperialUnit.pound;
    }
    if (key.startsWith('pint') || key == 'pt') return ImperialUnit.pint;
    if (key.startsWith('quart') || key.startsWith('qt')) {
      return ImperialUnit.quart;
    }
    if (key.startsWith('gal')) return ImperialUnit.gallon;
    if (key.startsWith('stick')) return ImperialUnit.stick;
    if (key.startsWith('pinch')) return ImperialUnit.pinch;
    if (key.startsWith('dash')) return ImperialUnit.dash;
    if (key.startsWith('handful')) return ImperialUnit.handful;
    if (key.startsWith('can') || key.startsWith('tin')) return ImperialUnit.can;
    if (key.startsWith('clove')) return ImperialUnit.clove;
    if (key.startsWith('bunch')) return ImperialUnit.bunch;
    return ImperialUnit.package;
  }

  static const Map<String, String> _numberWords = {
    'a': '1',
    'an': '1',
    'one': '1',
    'two': '2',
    'three': '3',
    'four': '4',
    'five': '5',
    'six': '6',
    'half a': '1/2',
    'half an': '1/2',
  };

  /// Vereinheitlicht englische Mengen: „a pinch“ → „1 pinch“, „2 to 3“ →
  /// „2-3“, „1-1/2“ und „1 and 1/2“ → „1 1/2“.
  static String normalizeAmount(String text) {
    var result = text.trim();
    final word = RegExp(
      r'^(half an?|an?|one|two|three|four|five|six)\s+(?=\S)',
      caseSensitive: false,
    ).firstMatch(result);
    if (word != null) {
      final rest = result.substring(word.end);
      // „an onion“ bleibt stehen; nur vor einer Einheit wird gezählt.
      if (_unitWord.hasMatch(rest) || _unitLetter.hasMatch(rest)) {
        result = '${_numberWords[word[1]!.toLowerCase()]} $rest';
      }
    }
    return result
        .replaceFirstMapped(
          RegExp(r'^(\d+)\s*(?:-|\s+and\s+)\s*(\d+/\d+)(?=\s|$)'),
          (match) => '${match[1]} ${match[2]}',
        )
        .replaceFirstMapped(
          RegExp('^($_amount)\\s+to\\s+($_amount)(?=\\s|\$)'),
          (match) => '${match[1]}-${match[2]}',
        );
  }

  static final RegExp _metricInParentheses = RegExp(
    r'\(\s*(?:about\s+|approx\.?\s+|ca\.?\s+)?(\d+(?:[.,]\d+)?)\s*'
    r'(g|kg|ml|l)\s*\)',
    caseSensitive: false,
  );

  /// Zerlegt eine englische Zutatenzeile mit Menge. Zeilen ohne Menge
  /// sowie metrische Angaben („250 g flour“) ergeben `null`.
  static EnglishIngredient? parse(String text) {
    final normalized = normalizeAmount(text);
    final line = Quantities.parseLine(normalized);
    if (line.amount == null || line.unit != null) return null;
    var rest = line.name.trim();
    String? size;
    final sizeMatch = RegExp(r'^\(([^)]*)\)\s*').firstMatch(rest);
    if (sizeMatch != null) {
      size = sizeMatch[1]!.trim();
      rest = rest.substring(sizeMatch.end);
    }
    ImperialUnit? unit;
    final letter = _unitLetter.firstMatch(rest);
    final word = _unitWord.firstMatch(rest);
    if (word != null) {
      unit = _unitOf(word[1]!);
      rest = rest.substring(word.end);
    } else if (letter != null) {
      unit = _unitOf(letter[0]!);
      rest = rest.substring(letter.end);
    }
    rest = rest.replaceFirst(RegExp(r'^\.?\s*'), '');
    ({double value, String unit})? metric;
    final metricMatch = _metricInParentheses.firstMatch(rest);
    if (metricMatch != null) {
      final value = Quantities.parseNumber(metricMatch[1]!);
      final metricUnit = Units.normalize(metricMatch[2]!);
      if (value != null && value > 0 && metricUnit != null) {
        metric = (value: value, unit: metricUnit);
        rest = rest.replaceRange(metricMatch.start, metricMatch.end, ' ');
      }
    }
    // „(½ cup)“ direkt nach der Einheit wiederholt nur die Menge.
    rest = rest.replaceFirst(
      RegExp(r'^\(\s*[\d½¼¾⅓⅔/ .-]+\s*[\p{L} .]{1,12}\)\s*', unicode: true),
      '',
    );
    rest = rest
        .replaceFirst(RegExp(r'^of\s+', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'\s+([,)])'), r'$1')
        .trim();
    return EnglishIngredient(
      amount: line.amount!,
      amountText: line.amountText.replaceAll(RegExp(r'\s*[-–—]\s*'), '–'),
      unit: unit,
      name: rest,
      size: size,
      metric: metric,
    );
  }

  // „Flour, 2 cups“, „butter 115g“, „Milk: 1 cup“.
  static final RegExp _trailingAmount = RegExp(
    '^([^\\d]{2,40}?)\\s*[:,\\-–]?\\s*($_amount(?:\\s*[-–]\\s*$_amount)?)'
    r'\s*(cups?|tablespoons?|tbsps?|tbs|teaspoons?|tsps?|ounces?|oz|'
    r'pounds?|lbs?|g|kg|ml|l)\.?$',
    caseSensitive: false,
  );

  /// Stellt eine nachgestellte Menge nach vorn („Flour, 2 cups“ → „2 cups
  /// Flour“) oder liefert `null`.
  static String? leadingForm(String text) {
    final match = _trailingAmount.firstMatch(text.trim());
    if (match == null) return null;
    return '${match[2]!.trim()} ${match[3]!} ${match[1]!.trim()}';
  }

  // Wörter nach einer Zahl, die keine Zutat einleiten („350 degrees“,
  // „20 minutes“, „9-inch pan“).
  static final RegExp _notIngredientAfterNumber = RegExp(
    r'^(?:-?inch|in\.|°|º|degrees?|deg\b|f\b|c\b|minutes?|mins?\b|hours?|'
    r'hrs?\b|seconds?|secs?\b|times|x\b|%|cm|mm)',
    caseSensitive: false,
  );

  static final RegExp _quantityStart = RegExp(
    r'^(?:a |an )?(?:pinch|handful|dash|splash|drizzle|knob|few|couple|'
    r'little|some|sprigs? of|juice of|zest of|grated zest of)\b',
    caseSensitive: false,
  );

  static final RegExp _freeAmount = RegExp(
    r'\b(?:to taste|as needed|as required|for (?:serving|garnish|garnishing|'
    r'greasing|dusting|frying|drizzling|sprinkling|the pan)|to serve|'
    r'to garnish|optional)\)?$',
    caseSensitive: false,
  );

  /// Unbestimmte Menge am Anfang („a pinch of salt“, „juice of 1 lemon“).
  static bool isQuantityStart(String text) => _quantityStart.hasMatch(text);

  /// Freie Menge am Ende („salt and pepper to taste“, „oil for frying“).
  static bool hasFreeAmount(String text) => _freeAmount.hasMatch(text.trim());

  /// Sieht wie eine englische Zutatenzeile aus.
  static bool looksLikeIngredient(String text) {
    final clean = text.trim();
    if (clean.isEmpty || clean.length > 90) return false;
    final words = _words(_withoutParentheses(clean));
    if (leadingForm(clean) != null) return true;
    final parsed = parse(clean);
    if (parsed != null) {
      final name = _withoutParentheses(parsed.name);
      if (name.isEmpty || _notIngredientAfterNumber.hasMatch(name)) {
        return false;
      }
      final nameWords = _words(name);
      if (parsed.unit != null) {
        return nameWords.length <= 8 &&
            !(nameWords.length >= 6 && _endsSentence(clean));
      }
      return nameWords.length <= 6 &&
          !_endsSentence(clean) &&
          RegExp(r'\p{L}', unicode: true).hasMatch(name);
    }
    if (words.length > 8 || _endsSentence(clean)) return false;
    return isQuantityStart(clean) || hasFreeAmount(clean);
  }

  static String _withoutParentheses(String text) =>
      text.replaceAll(RegExp(r'\([^)]*\)'), ' ').trim();

  static bool _endsSentence(String text) =>
      RegExp(r'[.!?]["”)]?$').hasMatch(text.trim()) &&
      !RegExp(r'\b(?:oz|lb|lbs|tbsp|tsp|c|pkg|approx)\.$').hasMatch(text);

  static List<String> _words(String text) =>
      text.split(RegExp(r'\s+')).where((word) => word.isNotEmpty).toList();
}
