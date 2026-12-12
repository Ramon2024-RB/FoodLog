/// Vorbereitung englischer Rezepttexte für die Übersetzung ins Deutsche.
///
/// Übersetzt wird auf dem Gerät (iOS: Apples Translation-Framework). Damit
/// Mengen dabei nicht verfälscht werden, wird jede Zutatenzeile vorher in
/// Menge mit Einheit und Zutatennamen zerlegt; übersetzt wird nur der Name
/// („250 g all-purpose flour“ → „250 g“ + „all-purpose flour“). Englische
/// Löffelmaße heißen danach EL und TL.
library;

/// Eine Zutatenzeile, zerlegt in Mengenteil und Namen.
class TranslatableIngredient {
  const TranslatableIngredient(this.amount, this.name);

  /// Menge und Einheit samt folgendem Leerzeichen („250 g “, „2 EL “) oder
  /// leer, wenn die Zeile keine Menge hat.
  final String amount;

  /// Zutatenname, der übersetzt wird („all-purpose flour, sifted“).
  final String name;

  /// Setzt die Zeile mit dem übersetzten Namen wieder zusammen.
  String join(String translatedName) {
    final name = translatedName.trim();
    if (name.isEmpty) return amount.trimRight();
    return '$amount$name';
  }
}

abstract final class RecipeTranslation {
  static const String _number =
      r'(?:\d+\s+\d+/\d+|\d+\s*[½⅓⅔¼¾⅛⅜⅝⅞]|\d+/\d+|[½⅓⅔¼¾⅛⅜⅝⅞]|'
      r'\d+(?:[.,]\d+)?)';

  // Englische, metrische und deutsche Einheiten; die umgerechnete Fassung
  // enthält bereits g, ml, EL, TL, Dose usw.
  static const String _units =
      r'cups?|c\.|tablespoons?|tbsps?\.?|tbs\.?|tbl\.?|teaspoons?|tsps?\.?|'
      r'fl\.?\s?oz\.?|fluid\s+ounces?|ounces?|oz\.?|pounds?|lbs?\.?|pints?|'
      r'pt\.?|quarts?|qts?\.?|gallons?|gal\.?|sticks?|pinch(?:es)?|'
      r'dash(?:es)?|handfuls?|cans?|tins?|cloves?|bunch(?:es)?|packages?|'
      r'packets?|pkgs?\.?|sprigs?|slices?|'
      r'kg|mg|ml|cl|g|l|EL|TL|Prisen?|Msp\.?|Stück|Zehen?|Bund|Dosen?|'
      r'Packung(?:en)?|Spritzer|Handvoll|Becher|Gläser|Glas|Scheiben?';

  static RegExp _line(String units, {required bool caseSensitive}) => RegExp(
    // Mengenteil bis zur Einheit („about 1 1/2“, „2 to 3“, „1 (14-ounce)“).
    '^((?:(?:about|approx\\.?|ca\\.)\\s+)?'
    '(?:$_number(?:\\s*(?:[-–—]|to)\\s*$_number)?'
    '|an?\\s+(?=(?:$units)(?![\\p{L}])))'
    '\\s*(?:\\([^)]*\\)\\s*)?)'
    // Einheit.
    '((?:$units)(?![\\p{L}-]))?'
    // Rest des Mengenteils („ (120 g) “, „ of “).
    '(\\.?\\s*(?:\\([^)]*\\)\\s*)?(?:of\\s+)?)',
    caseSensitive: caseSensitive,
    unicode: true,
  );

  static final RegExp _withUnit = _line(_units, caseSensitive: false);

  // „T“ (Esslöffel) und „t“ (Teelöffel) unterscheiden sich nur in der
  // Groß- und Kleinschreibung.
  static final RegExp _withLetter = _line(r'[Tt]\.?', caseSensitive: true);

  /// Zerlegt eine Zutatenzeile in Mengenteil und Namen. Englische
  /// Löffelmaße im Mengenteil werden zu EL und TL. Zeilen ohne erkennbare
  /// Menge („salt and pepper to taste“) sind ganz Name.
  static TranslatableIngredient splitIngredient(String text) {
    final clean = text.trim();
    var match = _withUnit.firstMatch(clean);
    if (match != null && match[2] == null) {
      final letter = _withLetter.firstMatch(clean);
      if (letter != null && letter[2] != null) match = letter;
    }
    if (match == null) return TranslatableIngredient('', clean);
    final unit = match[2];
    final amount =
        '${match[1]!}${unit == null ? '' : _germanSpoon(unit) ?? unit}'
        '${match[3]!}';
    final name = clean.substring(match.end);
    // Eine Zahl, die direkt in ein Wort übergeht („10-inch tortillas“),
    // ist keine Menge.
    if (name.isNotEmpty && !RegExp(r'\s$').hasMatch(amount)) {
      return TranslatableIngredient('', clean);
    }
    return TranslatableIngredient(amount, name);
  }

  /// „EL“ bzw. „TL“ für englische Löffelmaße, sonst `null`.
  static String? _germanSpoon(String unit) {
    final key = unit.replaceAll('.', '');
    if (key == 'T') return 'EL';
    if (key == 't') return 'TL';
    final lower = key.toLowerCase();
    if (lower.startsWith('tablespoon') || lower.startsWith('tb')) return 'EL';
    if (lower.startsWith('teaspoon') || lower.startsWith('tsp')) return 'TL';
    return null;
  }

  /// `true`, wenn [text] etwas zu übersetzen enthält (mindestens einen
  /// Buchstaben).
  static bool isTranslatable(String text) =>
      RegExp(r'\p{L}', unicode: true).hasMatch(text);
}

/// Sammelt die Texte eines Übersetzungsauftrags ohne Doppelte (z. B. gleiche
/// Zutatennamen in Original und umgerechneter Fassung) und ordnet die
/// Ergebnisse wieder zu.
class TranslationBatch {
  final List<String> _texts = [];
  final Map<String, int> _index = {};
  Map<String, String> _results = const {};

  /// Zu übersetzende Texte in der Reihenfolge des ersten Auftretens.
  List<String> get texts => List.unmodifiable(_texts);

  /// Nimmt [text] auf, wenn er etwas zu übersetzen enthält.
  void add(String text) {
    final clean = text.trim();
    if (!RecipeTranslation.isTranslatable(clean)) return;
    _index.putIfAbsent(clean, () {
      _texts.add(clean);
      return _texts.length - 1;
    });
  }

  /// Übernimmt die Übersetzungen in der Reihenfolge von [texts]. Liefert
  /// `false`, wenn die Anzahl nicht passt.
  bool resolve(List<String> translations) {
    if (translations.length != _texts.length) return false;
    _results = {
      for (final (index, text) in _texts.indexed) text: translations[index],
    };
    return true;
  }

  /// Übersetzung von [text]; Texte ohne Übersetzung bleiben unverändert.
  String translate(String text) {
    final clean = text.trim();
    final translated = _results[clean]?.trim();
    return translated == null || translated.isEmpty ? clean : translated;
  }

  /// Übersetzt eine Zutatenzeile: Mengenteil bleibt, Name wird übersetzt.
  String translateIngredient(String text) {
    final parts = RecipeTranslation.splitIngredient(text);
    return parts.join(translate(parts.name));
  }

  /// Nimmt den Namen einer Zutatenzeile auf.
  void addIngredient(String text) =>
      add(RecipeTranslation.splitIngredient(text).name);
}
