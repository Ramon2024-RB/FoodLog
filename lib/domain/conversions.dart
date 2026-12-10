/// Umrechnung von Mengen einer Zutat zwischen Einheiten.
///
/// Gewicht (g/kg) und Volumen (ml/l, EL/TL) werden direkt umgerechnet. Für
/// häufige Zutaten gibt es zusätzlich Richtwerte für Stück ↔ g und EL ↔ g;
/// Flüssigkeiten werden mit 1 ml ≈ 1 g gerechnet.
library;

import 'ingredient_names.dart';
import 'units.dart';

abstract final class IngredientConversions {
  /// Gewicht eines Stücks in Gramm (Richtwerte, mittlere Größe).
  static const Map<String, double> _gramsPerPiece = {
    'Ei': 60,
    'Zwiebel': 80,
    'Schalotte': 30,
    'Kartoffel': 150,
    'Karotte': 80,
    'Tomate': 100,
    'Paprika': 150,
    'Apfel': 150,
    'Banane': 120,
    'Zitrone': 100,
    'Zucchini': 250,
    'Gurke': 400,
    'Butter': 250,
    'Hefe': 42,
  };

  /// Gewicht eines Esslöffels in Gramm.
  static const Map<String, double> _gramsPerTablespoon = {
    'Mehl': 10,
    'Zucker': 15,
    'Butter': 15,
    'Puderzucker': 10,
    'Speisestärke': 10,
    'Salz': 15,
    'Kakao': 8,
    'Haferflocken': 6,
    'Honig': 20,
    'Senf': 15,
    'Tomatenmark': 15,
    'Quark': 20,
    'Joghurt': 15,
    'Schmand': 15,
  };

  /// Flüssigkeiten: 1 ml ≈ 1 g.
  static const List<String> _liquids = [
    'Wasser',
    'Milch',
    'Sahne',
    'Saure Sahne',
    'Öl',
    'Brühe',
    'Wein',
    'Weißwein',
    'Rotwein',
    'Essig',
    'Saft',
    'Orangensaft',
    'Zitronensaft',
    'Buttermilch',
    'Kokosmilch',
    'Sojasauce',
    'Bier',
    'Hafermilch',
  ];

  static const double _tablespoonsPerTeaspoon = 1 / 3;

  static Map<String, double>? _pieces;
  static Map<String, double>? _spoons;
  static Set<String>? _liquidKeys;

  static Map<String, double> get _pieceTable => _pieces ??= {
    for (final entry in _gramsPerPiece.entries)
      IngredientNames.key(entry.key): entry.value,
  };

  static Map<String, double> get _spoonTable => _spoons ??= {
    for (final entry in _gramsPerTablespoon.entries)
      IngredientNames.key(entry.key): entry.value,
  };

  static Set<String> get _liquidTable =>
      _liquidKeys ??= _liquids.map(IngredientNames.key).toSet();

  /// Rechnet [value] in [fromUnit] für die Zutat mit Schlüssel [key]
  /// (siehe [IngredientNames.key]) in [toUnit] um. Liefert `null`, wenn sich
  /// die Einheiten nicht sinnvoll umrechnen lassen.
  static double? convert(
    double value,
    String fromUnit,
    String toUnit,
    String key,
  ) {
    final from = Units.normalize(fromUnit) ?? fromUnit;
    final to = Units.normalize(toUnit) ?? toUnit;
    if (from == to) return value;
    final source = Units.toBase(value, from);
    final unitOfTarget = Units.toBase(1, to);
    if (source == null || unitOfTarget == null) return null;
    // Löffel sind für trockene Zutaten keine Volumenangabe, sondern ein
    // Gewicht (1 EL Mehl ≈ 10 g). Zwischen Löffel und ml rechnen deshalb
    // nur Flüssigkeiten direkt; EL ↔ TL geht immer.
    final spoonToVolume =
        (Units.kindOf(from) == UnitKind.spoon) !=
        (Units.kindOf(to) == UnitKind.spoon);
    if (source.unit == unitOfTarget.unit &&
        !(spoonToVolume && !_liquidTable.contains(key))) {
      return source.value / unitOfTarget.value;
    }
    final grams = _grams(value, from, key);
    final gramsPerTarget = _grams(1, to, key);
    if (grams == null || gramsPerTarget == null || gramsPerTarget <= 0) {
      return null;
    }
    return grams / gramsPerTarget;
  }

  /// Rechnet in die Grundeinheit von [targetUnit] um (g, ml oder eine
  /// Zähleinheit wie Stück).
  static double? convertToBaseOf(
    double value,
    String fromUnit,
    String targetUnit,
    String key,
  ) {
    final base = baseUnitOf(targetUnit);
    if (base == null) return null;
    return convert(value, fromUnit, base, key);
  }

  /// Grundeinheit: g, ml oder die Zähleinheit selbst; `null` für Prise/Msp.
  static String? baseUnitOf(String unit) => Units.toBase(1, unit)?.unit;

  static double? _grams(double value, String unit, String key) {
    final canonical = Units.normalize(unit) ?? unit;
    switch (Units.kindOf(canonical)) {
      case UnitKind.mass:
        return Units.toBase(value, canonical)!.value;
      case UnitKind.volume:
        if (!_liquidTable.contains(key)) return null;
        return Units.toBase(value, canonical)!.value;
      case UnitKind.spoon:
        final tablespoons = canonical == Units.teaspoon
            ? value * _tablespoonsPerTeaspoon
            : value;
        final perSpoon = _spoonTable[key];
        if (perSpoon != null) return tablespoons * perSpoon;
        if (_liquidTable.contains(key)) {
          return Units.toBase(value, canonical)!.value;
        }
        return null;
      case UnitKind.count:
        if (canonical != Units.piece) return null;
        final perPiece = _pieceTable[key];
        return perPiece == null ? null : value * perPiece;
      case UnitKind.pinch:
        return null;
    }
  }
}
