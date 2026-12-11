/// Gemeinsame Einheiten für Rezepte, Vorrat und Einkaufsliste.
///
/// Alle Eingaben werden auf eine dieser kanonischen Schreibweisen abgebildet,
/// damit Vorratsabgleich und Zusammenführen auf der Einkaufsliste
/// zuverlässig funktionieren.
library;

/// Art einer Einheit – bestimmt Umrechnung, Rundung und Skalierung.
enum UnitKind {
  /// Gewicht, Basiseinheit Gramm.
  mass,

  /// Volumen, Basiseinheit Milliliter.
  volume,

  /// Löffelmaße (EL, TL) – werden im Abgleich in Milliliter umgerechnet.
  spoon,

  /// Zählbare Einheiten wie Stück, Dose oder Bund.
  count,

  /// Kleinstmengen wie Prise oder Messerspitze – werden nie skaliert.
  pinch,
}

/// Menge in einer Basiseinheit (g, ml oder eine Zähleinheit).
class BaseQuantity {
  const BaseQuantity(this.value, this.unit);

  final double value;
  final String unit;
}

abstract final class Units {
  static const String gram = 'g';
  static const String kilogram = 'kg';
  static const String milliliter = 'ml';
  static const String liter = 'l';
  static const String tablespoon = 'EL';
  static const String teaspoon = 'TL';
  static const String pinch = 'Prise';
  static const String knifePoint = 'Msp.';
  static const String piece = 'Stück';
  static const String clove = 'Zehe';

  /// Auswahlliste in der Reihenfolge, in der sie angezeigt wird.
  static const List<String> all = [
    gram,
    kilogram,
    milliliter,
    liter,
    tablespoon,
    teaspoon,
    pinch,
    knifePoint,
    piece,
    clove,
    'Bund',
    'Becher',
    'Dose',
    'Glas',
    'Packung',
    'Flasche',
    'Beutel',
    'Scheibe',
  ];

  // Ausgeschriebene Einheiten für VoiceOver: Einzahl und Mehrzahl.
  static const Map<String, (String, String)> _spoken = {
    gram: ('Gramm', 'Gramm'),
    kilogram: ('Kilogramm', 'Kilogramm'),
    _milligram: ('Milligramm', 'Milligramm'),
    milliliter: ('Milliliter', 'Milliliter'),
    liter: ('Liter', 'Liter'),
    tablespoon: ('Esslöffel', 'Esslöffel'),
    teaspoon: ('Teelöffel', 'Teelöffel'),
    pinch: ('Prise', 'Prisen'),
    knifePoint: ('Messerspitze', 'Messerspitzen'),
    piece: ('Stück', 'Stück'),
    clove: ('Zehe', 'Zehen'),
    'Dose': ('Dose', 'Dosen'),
    'Packung': ('Packung', 'Packungen'),
    'Flasche': ('Flasche', 'Flaschen'),
    'Scheibe': ('Scheibe', 'Scheiben'),
  };

  /// Einheit ausgeschrieben für VoiceOver, z. B. „l“ → „Liter“, bei
  /// Mengen über 1 in der Mehrzahl („2 Packungen“).
  static String spoken(String unit, double quantity) {
    final forms = _spoken[unit];
    if (forms == null) return unit;
    return quantity > 1 ? forms.$2 : forms.$1;
  }

  /// Standardeinheit für neue Einträge im Vorrat und auf der Einkaufsliste.
  static const String defaultUnit = piece;

  // Milligramm ist keine Auswahl-Einheit, wird in Rezepttexten aber erkannt.
  static const String _milligram = 'mg';

  static const Map<String, String> _aliases = {
    'g': gram,
    'gr': gram,
    'gramm': gram,
    'kg': kilogram,
    'kilo': kilogram,
    'kilogramm': kilogram,
    'mg': _milligram,
    'milligramm': _milligram,
    'ml': milliliter,
    'milliliter': milliliter,
    'l': liter,
    'ltr': liter,
    'liter': liter,
    'el': tablespoon,
    'essloeffel': tablespoon,
    'tl': teaspoon,
    'teeloeffel': teaspoon,
    'prise': pinch,
    'prisen': pinch,
    'msp': knifePoint,
    'messerspitze': knifePoint,
    'messerspitzen': knifePoint,
    'stueck': piece,
    'stk': piece,
    'st': piece,
    // Eine Knolle Knoblauch ist ein Stück – Zehen bleiben davon getrennt.
    'knolle': piece,
    'knollen': piece,
    'zehe': clove,
    'zehen': clove,
    'bund': 'Bund',
    'bunde': 'Bund',
    'becher': 'Becher',
    'dose': 'Dose',
    'dosen': 'Dose',
    'glas': 'Glas',
    'glaeser': 'Glas',
    'packung': 'Packung',
    'packungen': 'Packung',
    'pck': 'Packung',
    'pkg': 'Packung',
    'pack': 'Packung',
    'paeckchen': 'Packung',
    'flasche': 'Flasche',
    'flaschen': 'Flasche',
    'beutel': 'Beutel',
    'scheibe': 'Scheibe',
    'scheiben': 'Scheibe',
  };

  /// Vereinfacht Text für Vergleiche: Kleinschreibung, Umlaute ausgeschrieben,
  /// Akzente entfernt („Crème fraîche“ → „creme fraiche“), Satzzeichen
  /// entfernt.
  static String simplify(String text) =>
      composeAccents(text)
          .trim()
          .toLowerCase()
          .replaceAll('ä', 'ae')
          .replaceAll('ö', 'oe')
          .replaceAll('ü', 'ue')
          .replaceAll('ß', 'ss')
          .replaceAll(RegExp('[éèêë]'), 'e')
          .replaceAll(RegExp('[áàâ]'), 'a')
          .replaceAll(RegExp('[íìîï]'), 'i')
          .replaceAll(RegExp('[óòô]'), 'o')
          .replaceAll(RegExp('[úùû]'), 'u')
          .replaceAll('ç', 'c')
          .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

  // Zerlegte Buchstaben (Grundbuchstabe + Akzent, wie sie z. B. aus der
  // Spracheingabe oder von macOS kommen können) und ihre zusammengesetzte
  // Form (Unicode-Normalform C).
  static const Map<String, String> _composed = {
    'a\u0300': 'à',
    'a\u0301': 'á',
    'a\u0302': 'â',
    'a\u0308': 'ä',
    'a\u0303': 'ã',
    'e\u0300': 'è',
    'e\u0301': 'é',
    'e\u0302': 'ê',
    'e\u0308': 'ë',
    'e\u0327': 'ȩ',
    'e\u0303': 'ẽ',
    'i\u0300': 'ì',
    'i\u0301': 'í',
    'i\u0302': 'î',
    'i\u0308': 'ï',
    'i\u0303': 'ĩ',
    'o\u0300': 'ò',
    'o\u0301': 'ó',
    'o\u0302': 'ô',
    'o\u0308': 'ö',
    'o\u0303': 'õ',
    'u\u0300': 'ù',
    'u\u0301': 'ú',
    'u\u0302': 'û',
    'u\u0308': 'ü',
    'u\u0303': 'ũ',
    'A\u0300': 'À',
    'A\u0301': 'Á',
    'A\u0302': 'Â',
    'A\u0308': 'Ä',
    'A\u0303': 'Ã',
    'E\u0300': 'È',
    'E\u0301': 'É',
    'E\u0302': 'Ê',
    'E\u0308': 'Ë',
    'E\u0327': 'Ȩ',
    'E\u0303': 'Ẽ',
    'I\u0300': 'Ì',
    'I\u0301': 'Í',
    'I\u0302': 'Î',
    'I\u0308': 'Ï',
    'I\u0303': 'Ĩ',
    'O\u0300': 'Ò',
    'O\u0301': 'Ó',
    'O\u0302': 'Ô',
    'O\u0308': 'Ö',
    'O\u0303': 'Õ',
    'U\u0300': 'Ù',
    'U\u0301': 'Ú',
    'U\u0302': 'Û',
    'U\u0308': 'Ü',
    'U\u0303': 'Ũ',
    'c\u0301': 'ć',
    'c\u0302': 'ĉ',
    'c\u0327': 'ç',
    'C\u0301': 'Ć',
    'C\u0302': 'Ĉ',
    'C\u0327': 'Ç',
    'n\u0300': 'ǹ',
    'n\u0301': 'ń',
    'n\u0327': 'ņ',
    'n\u0303': 'ñ',
    'N\u0300': 'Ǹ',
    'N\u0301': 'Ń',
    'N\u0327': 'Ņ',
    'N\u0303': 'Ñ',
    'y\u0300': 'ỳ',
    'y\u0301': 'ý',
    'y\u0302': 'ŷ',
    'y\u0308': 'ÿ',
    'y\u0303': 'ỹ',
    'Y\u0300': 'Ỳ',
    'Y\u0301': 'Ý',
    'Y\u0302': 'Ŷ',
    'Y\u0308': 'Ÿ',
    'Y\u0303': 'Ỹ',
  };

  static final RegExp _decomposed = RegExp(
    '[A-Za-z][\\u0300\\u0301\\u0302\\u0303\\u0308\\u0327]',
  );

  /// Setzt zerlegte Buchstaben mit Akzent zusammen (Normalform C für alle
  /// im Deutschen und Französischen üblichen Zeichen), damit „ü“ immer
  /// gleich verglichen wird. Entspricht in Swift
  /// `precomposedStringWithCanonicalMapping`.
  static String composeAccents(String text) => text.replaceAllMapped(
    _decomposed,
    (match) => _composed[match[0]!] ?? match[0]!,
  );

  /// Liefert die kanonische Schreibweise oder `null`, wenn der Text keine
  /// bekannte Einheit ist.
  static String? normalize(String raw) {
    final key = simplify(raw);
    if (key.isEmpty) return null;
    return _aliases[key];
  }

  /// Einheitenauswahl für ein Formular. Unbekannte, bereits gespeicherte
  /// Einheiten bleiben auswählbar, damit beim Bearbeiten nichts verloren geht.
  static List<String> choicesFor(String? current) {
    if (current == null || current.isEmpty || all.contains(current)) {
      return all;
    }
    return [...all, current];
  }

  /// Bestimmt, welche Einheit ein Formular für einen gespeicherten Wert
  /// vorauswählt: bekannte Schreibweisen werden vereinheitlicht.
  static String selectionFor(String? stored) {
    if (stored == null || stored.trim().isEmpty) return defaultUnit;
    return normalize(stored) ?? stored;
  }

  static UnitKind kindOf(String unit) {
    switch (unit) {
      case gram:
      case kilogram:
      case _milligram:
        return UnitKind.mass;
      case milliliter:
      case liter:
        return UnitKind.volume;
      case tablespoon:
      case teaspoon:
        return UnitKind.spoon;
      case pinch:
      case knifePoint:
        return UnitKind.pinch;
      default:
        return UnitKind.count;
    }
  }

  /// Rechnet in eine vergleichbare Basiseinheit um. Kleinstmengen (Prise,
  /// Msp.) lassen sich nicht sinnvoll vergleichen und liefern `null`.
  static BaseQuantity? toBase(double value, String unit) {
    if (!value.isFinite || value < 0) return null;
    final canonical = normalize(unit) ?? unit;
    switch (canonical) {
      case kilogram:
        return BaseQuantity(value * 1000, gram);
      case _milligram:
        return BaseQuantity(value / 1000, gram);
      case liter:
        return BaseQuantity(value * 1000, milliliter);
      case tablespoon:
        return BaseQuantity(value * 15, milliliter);
      case teaspoon:
        return BaseQuantity(value * 5, milliliter);
      case pinch:
      case knifePoint:
        return null;
      default:
        return BaseQuantity(value, canonical);
    }
  }
}
