/// Abgleich zwischen Rezeptzutaten und Vorrat.
///
/// Der Abgleich liest nur. Gespeichert wird erst, wenn die Person fehlende
/// Zutaten ausdrücklich auf die Einkaufsliste übernimmt.
library;

import '../data/models/pantry_item.dart';
import '../data/models/recipe.dart';
import '../data/models/shopping_item.dart';
import 'conversions.dart';
import 'ingredient_names.dart';
import 'quantity.dart';
import 'shelf_life.dart';
import 'units.dart';

enum IngredientState {
  available,
  missing,
  insufficient,
  verify,

  /// Grundzutat ohne Vorratseintrag (z. B. Wasser) oder Kleinstmenge
  /// („nach Geschmack“, Prise): gilt nie als fehlend.
  assumed,
}

/// Benötigte Zutat für die gewählte Menge.
class Requirement {
  const Requirement({
    required this.original,
    required this.name,
    required this.amount,
    required this.unit,
    required this.negligible,
  });

  final String original;
  final String name;

  /// Bereits umgerechnete Menge oder `null`.
  final Amount? amount;

  /// Kanonische Einheit; Zahlen ohne Einheit zählen als Stück.
  final String unit;

  /// Prise, Messerspitze oder „nach Geschmack“.
  final bool negligible;

  String get key => IngredientNames.key(name);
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

  /// Fehlende Menge oder `null`, wenn sie unklar ist.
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
      .where(
        (item) =>
            item.state == IngredientState.available ||
            item.state == IngredientState.assumed,
      )
      .length;

  int get missing => ingredients.where((item) => item.canShop).length;

  int get verify =>
      ingredients.where((item) => item.state == IngredientState.verify).length;

  bool get ready => ingredients.isNotEmpty && missing == 0 && verify == 0;

  List<IngredientResult> get canShop =>
      ingredients.where((item) => item.canShop).toList();

  /// Fehlende Zutaten für die Einkaufsliste; gleiche Zutaten werden über
  /// den Vergleichsschlüssel zusammengefasst und summiert. Unklare Mengen
  /// werden ohne Mengenangabe übernommen.
  List<ShoppingNeed> shoppingNeeds() {
    final combined = <String, ShoppingNeed>{};
    for (final entry in canShop) {
      final needed = entry.shortfall;
      final name = entry.requirement.name.trim();
      final key = entry.requirement.key;
      final unit = needed?.unit ?? Units.defaultUnit;
      final mapKey = '$key|${IngredientConversions.baseUnitOf(unit) ?? unit}';
      final previous = combined[mapKey];
      if (previous == null) {
        combined[mapKey] = ShoppingNeed(
          name: name,
          quantity: needed?.value ?? 0,
          unit: unit,
          placeholder: needed == null,
        );
      } else {
        previous.quantity += needed?.value ?? 0;
        previous.placeholder = previous.placeholder || needed == null;
      }
    }
    // Erst nach dem Zusammenfassen aufrunden, damit sich Rundungen nicht
    // pro Zeile aufaddieren.
    for (final need in combined.values) {
      if (need.quantity > 0) {
        need.quantity = IngredientMatcher.roundUpForShopping(need.quantity);
      }
    }
    return combined.values.toList();
  }
}

abstract final class IngredientMatcher {
  static const double _epsilon = 0.00001;

  /// Zutaten, die immer im Haus sind, auch ohne Vorratseintrag.
  static final Set<String> _alwaysAvailable = {IngredientNames.key('Wasser')};

  /// `true` für Zutaten wie Wasser, die nie eingekauft werden müssen.
  static bool isAlwaysAvailable(String name) =>
      _alwaysAvailable.contains(IngredientNames.key(name));

  /// `true`, wenn [item] die Zutat mit Vergleichsschlüssel [key] ist.
  static bool sameIngredient(PantryItem item, String key) =>
      key.isNotEmpty && IngredientNames.key(item.name) == key;

  /// Zerlegt eine Zutatenzeile und rechnet sie von [baseYield] auf [target]
  /// um.
  static Requirement parse(String original, int baseYield, int target) {
    final line = Quantities.parseLine(original);
    final amount = line.amount;
    if (amount == null || line.name.isEmpty) {
      return Requirement(
        original: line.original,
        name: line.original,
        amount: null,
        unit: Units.defaultUnit,
        negligible: line.isNegligible,
      );
    }
    final factor = target / (baseYield > 0 ? baseYield : 1);
    return Requirement(
      original: line.original,
      name: line.name,
      amount: line.isScalable ? amount.scaled(factor) : amount,
      unit: line.unit ?? _implicitUnit(line.name),
      negligible: line.isNegligible,
    );
  }

  /// Alle Zutaten eines Rezepts (ohne Zwischenüberschriften) für [target].
  static List<Requirement> requirements(Recipe recipe, int target) => [
    for (final line in recipe.ingredientLines)
      parse(line, recipe.yieldCount, target),
  ];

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

  /// Menge für die Einkaufsliste in einer sinnvollen Grundeinheit:
  /// Löffelmaße trockener Zutaten werden, wenn möglich, in Gramm umgerechnet.
  static BaseQuantity shoppingQuantity(double value, String unit, String key) {
    if (Units.kindOf(unit) == UnitKind.spoon) {
      final grams = IngredientConversions.convert(value, unit, Units.gram, key);
      if (grams != null) return BaseQuantity(grams, Units.gram);
    }
    return Units.toBase(value, unit) ?? BaseQuantity(value, unit);
  }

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
    final day = ShelfLife.dateOnly(today ?? DateTime.now());
    final keys = {
      for (final item in pantry) item.id: IngredientNames.key(item.name),
    };
    final result = <IngredientResult>[];

    for (final requirement in requirements(recipe, servings)) {
      final amount = requirement.amount;
      final key = requirement.key;
      final displayNeeded = amount == null
          ? requirement.original
          : '${Quantities.formatAmount(amount, requirement.unit)} '
                '${requirement.name}';
      IngredientResult build(
        IngredientState state,
        String note, [
        BaseQuantity? shortfall,
      ]) => IngredientResult(
        requirement: requirement,
        state: state,
        displayNeeded: displayNeeded,
        shortfall: shortfall,
        note: note,
      );

      final sameName = pantry
          .where((item) => key.isNotEmpty && keys[item.id] == key)
          .toList();
      if (sameName.any((item) => item.staple)) {
        result.add(build(IngredientState.available, 'Immer im Haus'));
        continue;
      }
      if (_alwaysAvailable.contains(key)) {
        result.add(build(IngredientState.assumed, 'Immer vorhanden'));
        continue;
      }
      // Ware mit überschrittenem Verbrauchsdatum zählt nicht als vorhanden.
      final options = sameName
          .where((item) => item.quantity > 0)
          .where((item) => !ShelfLife.isUnsafe(item, day))
          .toList();
      final hasUnsafe = sameName.any(
        (item) => item.quantity > 0 && ShelfLife.isUnsafe(item, day),
      );

      if (requirement.negligible) {
        result.add(
          options.isEmpty
              ? build(IngredientState.assumed, 'Nach Geschmack')
              : build(IngredientState.available, 'Vorhanden'),
        );
        continue;
      }

      final wanted = amount == null
          ? null
          : shoppingQuantity(amount.maximum, requirement.unit, key);

      if (options.isEmpty) {
        result.add(
          build(
            IngredientState.missing,
            hasUnsafe
                ? 'Verbrauchsdatum überschritten – nicht mehr verwenden'
                : wanted == null
                ? 'Menge unklar – beim Einkauf kontrollieren'
                : 'Nicht im Vorrat',
            wanted,
          ),
        );
        continue;
      }

      final freshOptions = options.where((item) {
        return ShelfLife.of(item, day).level != ExpiryLevel.bestBeforeExpired;
      }).toList();
      final hasOldMhd = freshOptions.length != options.length;
      if (freshOptions.isEmpty) {
        result.add(
          build(
            IngredientState.verify,
            'MHD überschritten – Verwendbarkeit prüfen',
          ),
        );
        continue;
      }

      if (wanted == null) {
        result.add(
          build(
            IngredientState.verify,
            'Vorhanden, benötigte Menge bitte prüfen',
          ),
        );
        continue;
      }

      // Vorrat in die Einheit der Anforderung umrechnen; zuerst ablaufende
      // Ware wird zuerst reserviert.
      freshOptions.sort(ShelfLife.consumeOrder);
      final comparable = <PantryItem, double>{};
      for (final item in freshOptions) {
        final converted = IngredientConversions.convert(
          remaining[item.id] ?? 0,
          item.unit,
          wanted.unit,
          key,
        );
        if (converted != null) comparable[item] = converted;
      }

      if (comparable.isEmpty) {
        result.add(
          build(
            IngredientState.verify,
            'Einheit im Vorrat passt nicht – bitte prüfen',
          ),
        );
        continue;
      }

      final available = comparable.values.fold(0.0, (sum, v) => sum + v);
      var toReserve = wanted.value;
      for (final entry in comparable.entries) {
        if (toReserve <= _epsilon) break;
        final stock = entry.value;
        if (stock <= _epsilon) continue;
        final take = stock < toReserve ? stock : toReserve;
        final left = remaining[entry.key.id] ?? 0;
        final newRemaining = left - take / stock * left;
        remaining[entry.key.id] = newRemaining > 0 ? newRemaining : 0.0;
        toReserve -= take;
      }

      if (available + _epsilon >= wanted.value) {
        result.add(build(IngredientState.available, 'Ausreichend vorhanden'));
      } else if (hasOldMhd) {
        result.add(
          build(
            IngredientState.verify,
            'Ein Teil des Vorrats hat das MHD überschritten – Menge prüfen',
          ),
        );
      } else {
        final shortfall = BaseQuantity(wanted.value - available, wanted.unit);
        result.add(
          build(
            IngredientState.insufficient,
            'Es fehlen ${formatBase(shortfall)}',
            shortfall,
          ),
        );
      }
    }
    return RecipeMatch(recipe, servings, result);
  }
}
