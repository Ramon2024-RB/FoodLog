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
  static String simplify(String text) => text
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
