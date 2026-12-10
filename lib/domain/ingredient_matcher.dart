/// Abgleich zwischen Rezeptzutaten und Vorrat.
///
/// Der Abgleich liest nur. Gespeichert wird erst, wenn die Person fehlende
/// Zutaten ausdrücklich auf die Einkaufsliste übernimmt.
library;

import '../data/models/pantry_item.dart';
import '../data/models/recipe.dart';
import '../data/models/shopping_item.dart';
import 'quantity.dart';
import 'units.dart';

enum IngredientState { available, missing, insufficient, verify }

/// Benötigte Zutat für die gewählte Portionszahl.
class Requirement {
  const Requirement({
    required this.original,
    required this.name,
    required this.amount,
    required this.unit,
  });

  final String original;
  final String name;

  /// Bereits auf die Portionszahl umgerechnete Menge oder `null`.
  final Amount? amount;

  /// Kanonische Einheit; Zahlen ohne Einheit zählen als Stück.
  final String unit;
}

class IngredientResult {
  const IngredientResult({
    required this.requirement,
    required this.state,
    required this.displayNeeded,
    this.shortfall,
    this.note = '',
  });

  final Requirement requirement;
  final IngredientState state;
  final String displayNeeded;

  /// Fehlende Menge in Basiseinheit oder `null`, wenn sie unklar ist.
  final BaseQuantity? shortfall;
  final String note;

  bool get canShop =>
      state == IngredientState.missing || state == IngredientState.insufficient;
}

class RecipeMatch {
  const RecipeMatch(this.recipe, this.servings, this.ingredients);

  final Recipe recipe;
  final int servings;
  final List<IngredientResult> ingredients;

  int get available => ingredients
      .where((item) => item.state == IngredientState.available)
      .length;

  int get missing => ingredients.where((item) => item.canShop).length;

  int get verify =>
      ingredients.where((item) => item.state == IngredientState.verify).length;

  bool get ready => ingredients.isNotEmpty && missing == 0 && verify == 0;

  List<IngredientResult> get canShop =>
      ingredients.where((item) => item.canShop).toList();

  /// Fehlende Zutaten für die Einkaufsliste; gleiche Zutaten mit gleicher
  /// Einheit werden zusammengefasst. Unklare Mengen werden zu einem
  /// Platzhalter von 1 Stück.
  List<ShoppingNeed> shoppingNeeds() {
    final combined = <String, ShoppingNeed>{};
    for (final entry in canShop) {
      final needed =
          entry.shortfall ?? const BaseQuantity(1, Units.defaultUnit);
      final name = entry.requirement.name.trim();
      final key = '${name.toLowerCase()}|${needed.unit}';
      final previous = combined[key];
      if (previous == null) {
        combined[key] = ShoppingNeed(
          name: name,
          quantity: needed.value,
          unit: needed.unit,
          placeholder: entry.shortfall == null,
        );
      } else {
        previous.quantity += needed.value;
        previous.placeholder = previous.placeholder || entry.shortfall == null;
      }
    }
    // Erst nach dem Zusammenfassen aufrunden, damit sich Rundungen nicht
    // pro Zeile aufaddieren.
    for (final need in combined.values) {
      need.quantity = IngredientMatcher.roundUpForShopping(need.quantity);
    }
    return combined.values.toList();
  }
}

abstract final class IngredientMatcher {
  static const Map<String, String> _aliases = {
    'eier': 'ei',
    'zwiebeln': 'zwiebel',
    'tomaten': 'tomate',
    'kartoffeln': 'kartoffel',
    'karotten': 'karotte',
    'moehren': 'karotte',
    'moehre': 'karotte',
    'paprikas': 'paprika',
    'gurken': 'gurke',
    'aepfel': 'apfel',
    'bananen': 'banane',
    'nudeln': 'nudel',
    'knoblauchzehen': 'knoblauch',
    'knoblauchzehe': 'knoblauch',
    'knoblauchknolle': 'knoblauch',
    'knoblauchknollen': 'knoblauch',
  };

  static const List<String> _adjectives = [
    'frische ',
    'frischer ',
    'frisches ',
    'frischen ',
    'gehackte ',
    'gehackter ',
    'gehacktes ',
    'geschnittene ',
    'geschnittenen ',
    'geriebener ',
    'geriebene ',
    'etwas ',
  ];

  static const double _epsilon = 0.00001;

  /// Vergleichsschlüssel einer Zutat: Klammern, Zusätze nach Komma und
  /// typische Adjektive entfallen, Pluralformen werden vereinheitlicht.
  static String nameKey(String input) {
    var name = input
        .replaceAll(RegExp(r'\([^)]*\)'), ' ')
        .replaceAll(RegExp(r',.*$'), '')
        .replaceAll(RegExp(r'\bnach geschmack\b', caseSensitive: false), '')
        .trim();
    name = Units.simplify(name);
    for (final adjective in _adjectives) {
      if (name.startsWith(adjective)) {
        name = name.substring(adjective.length).trim();
      }
    }
    return _aliases[name] ?? name;
  }

  /// Zerlegt eine Zutatenzeile und rechnet sie auf [servings] Portionen um.
  static Requirement parse(String original, int baseServings, int servings) {
    final line = Quantities.parseLine(original);
    final amount = line.amount;
    if (amount == null || line.name.isEmpty) {
      return Requirement(
        original: line.original,
        name: line.original,
        amount: null,
        unit: Units.defaultUnit,
      );
    }
    final factor = servings / (baseServings > 0 ? baseServings : 1);
    return Requirement(
      original: line.original,
      name: line.name,
      amount: line.isScalable ? amount.scaled(factor) : amount,
      unit: line.unit ?? _implicitUnit(line.name),
    );
  }

  // Ohne Einheit zählt eine Zahl als Stück – außer bei „2 Knoblauchzehen",
  // die als Zehen gezählt werden und nicht als ganze Knollen.
  static String _implicitUnit(String name) {
    final simple = Units.simplify(name);
    return RegExp(r'zehen?$').hasMatch(simple) ? Units.clove : Units.piece;
  }

  /// Einkaufsmengen werden auf ganze Einheiten aufgerundet.
  static double roundUpForShopping(double value) {
    final rounded = (value - _epsilon).ceilToDouble();
    return rounded < 1 ? 1 : rounded;
  }

  static String formatBase(BaseQuantity quantity) =>
      Quantities.formatAmount(Amount(quantity.value), quantity.unit);

  static RecipeMatch match(
    Recipe recipe,
    List<PantryItem> pantry,
    int servings, {
    DateTime? today,
  }) {
    // Pro Rezept Mengen reservieren: Die gleiche Vorratsmenge darf nicht
    // für zwei Zutatenzeilen doppelt gezählt werden.
    final remaining = <String, double>{
      for (final item in pantry) item.id: item.quantity,
    };
    final result = <IngredientResult>[];
    final now = today ?? DateTime.now();
    final day = DateTime(now.year, now.month, now.day);

    for (final raw in recipe.ingredients) {
      final requirement = parse(raw, recipe.servings, servings);
      final amount = requirement.amount;
      final key = nameKey(requirement.name);
      final options = pantry
          .where(
            (item) =>
                key.isNotEmpty &&
                nameKey(item.name) == key &&
                item.quantity > 0,
          )
          .toList();
      final displayNeeded = amount == null
          ? requirement.original
          : '${Quantities.formatAmount(amount, requirement.unit)} '
                '${requirement.name}';
      final wanted = amount == null
          ? null
          : Units.toBase(amount.maximum, requirement.unit);

      if (options.isEmpty) {
        result.add(
          IngredientResult(
            requirement: requirement,
            state: IngredientState.missing,
            displayNeeded: displayNeeded,
            shortfall: wanted,
            note: wanted == null
                ? 'Menge unklar – beim Einkauf kontrollieren'
                : 'Nicht im Vorrat',
          ),
        );
        continue;
      }

      final freshOptions = options.where((item) {
        final date = item.bestBefore;
        if (date == null) return true;
        return !DateTime(date.year, date.month, date.day).isBefore(day);
      }).toList();
      final hasOldMhd = freshOptions.length != options.length;
      if (freshOptions.isEmpty) {
        result.add(
          IngredientResult(
            requirement: requirement,
            state: IngredientState.verify,
            displayNeeded: displayNeeded,
            note: 'MHD überschritten – Verwendbarkeit prüfen',
          ),
        );
        continue;
      }

      if (wanted == null) {
        result.add(
          IngredientResult(
            requirement: requirement,
            state: IngredientState.verify,
            displayNeeded: displayNeeded,
            note: 'Vorhanden, benötigte Menge bitte prüfen',
          ),
        );
        continue;
      }

      final comparable = <PantryItem>[];
      var available = 0.0;
      for (final item in freshOptions) {
        final stock = Units.toBase(remaining[item.id] ?? 0, item.unit);
        if (stock != null && stock.unit == wanted.unit) {
          comparable.add(item);
          available += stock.value;
        }
      }

      if (comparable.isEmpty) {
        result.add(
          IngredientResult(
            requirement: requirement,
            state: IngredientState.verify,
            displayNeeded: displayNeeded,
            note: 'Einheit im Vorrat passt nicht – bitte prüfen',
          ),
        );
        continue;
      }

      var toReserve = wanted.value;
      for (final item in comparable) {
        final left = remaining[item.id] ?? 0;
        final stock = Units.toBase(left, item.unit)!;
        if (stock.value <= _epsilon || toReserve <= _epsilon) continue;
        final take = stock.value < toReserve ? stock.value : toReserve;
        final newRemaining = left - take / stock.value * left;
        remaining[item.id] = newRemaining > 0 ? newRemaining : 0.0;
        toReserve -= take;
        if (toReserve < _epsilon) break;
      }

      if (available + _epsilon >= wanted.value) {
        result.add(
          IngredientResult(
            requirement: requirement,
            state: IngredientState.available,
            displayNeeded: displayNeeded,
            note: 'Ausreichend vorhanden',
          ),
        );
      } else if (hasOldMhd) {
        result.add(
          IngredientResult(
            requirement: requirement,
            state: IngredientState.verify,
            displayNeeded: displayNeeded,
            note:
                'Ein Teil des Vorrats hat das MHD überschritten – Menge prüfen',
          ),
        );
      } else {
        final shortfall = BaseQuantity(wanted.value - available, wanted.unit);
        result.add(
          IngredientResult(
            requirement: requirement,
            state: IngredientState.insufficient,
            displayNeeded: displayNeeded,
            shortfall: shortfall,
            note: 'Es fehlen ${formatBase(shortfall)}',
          ),
        );
      }
    }
    return RecipeMatch(recipe, servings, result);
  }
}
