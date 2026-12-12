/// „Zutaten der Woche auf die Einkaufsliste“: fasst die Zutaten geplanter
/// Rezepte zusammen und gleicht sie mit Vorrat und Einkaufsliste ab.
library;

import '../data/models/meal_plan_entry.dart';
import '../data/models/pantry_item.dart';
import '../data/models/recipe.dart';
import '../data/models/shopping_item.dart';
import 'conversions.dart';
import 'departments.dart';
import 'ingredient_matcher.dart';
import 'ingredient_names.dart';
import 'quantity.dart';
import 'shelf_life.dart';
import 'units.dart';

/// Warum eine Zeile vorab abgewählt ist.
enum PlanLineReason {
  none,

  /// Genug im Vorrat.
  inPantry,

  /// Grundvorrat („Immer im Haus“).
  staple,

  /// Steht schon offen auf der Einkaufsliste.
  onList,
}

class PlanShoppingLine {
  PlanShoppingLine({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.department,
    required this.reason,
    required this.pantryText,
  }) : selected = reason == PlanLineReason.none;

  final String name;

  /// Menge in Grundeinheit; 0 = ohne Mengenangabe.
  final double quantity;
  final String unit;
  final Department department;
  final PlanLineReason reason;

  /// Vorhandene Vorratsmenge („500 g“) oder `null`.
  final String? pantryText;

  /// Haken in der Vorschau; vorab gesetzt, wenn nichts dagegen spricht.
  bool selected;

  String get quantityText =>
      quantity > 0 ? Quantities.formatAmount(Amount(quantity), unit) : '';

  /// Untertitel in der Vorschau.
  String? get subtitle => switch (reason) {
    PlanLineReason.staple => 'Immer im Haus',
    PlanLineReason.onList => 'Steht schon drauf',
    PlanLineReason.inPantry => 'Im Vorrat: $pantryText',
    PlanLineReason.none => pantryText == null ? null : 'Im Vorrat: $pantryText',
  };

  ShoppingNeed toNeed() => ShoppingNeed(
    name: name,
    quantity: quantity,
    unit: unit,
    placeholder: quantity <= 0,
  );
}

/// Summe einer Zutat in der Grundeinheit; Menge 0 = ohne Mengenangabe.
class IngredientSum {
  IngredientSum(this.name, this.key, this.unit, {this.negligible = false});

  final String name;
  final String key;
  final String unit;
  double quantity = 0;

  /// `true`, wenn die Zutat nur als Kleinstmenge vorkommt (Prise,
  /// „nach Geschmack“).
  bool negligible;
}

abstract final class PlanShopping {
  static const double _epsilon = 0.00001;

  /// Fasst Zutaten zusammen: gleiche Zutaten mit umrechenbarer Einheit
  /// werden in der Grundeinheit summiert. Zutaten ohne Menge oder als
  /// Kleinstmenge erscheinen nur, wenn sie sonst nirgends vorkommen; Wasser
  /// erscheint gar nicht.
  static List<IngredientSum> sumRequirements(
    Iterable<Requirement> requirements,
  ) {
    final sums = <String, IngredientSum>{};
    for (final requirement in requirements) {
      final key = requirement.key;
      if (key.isEmpty ||
          IngredientMatcher.isAlwaysAvailable(requirement.name)) {
        continue;
      }
      final amount = requirement.amount;
      if (amount == null || requirement.negligible) {
        // Ohne Menge nur aufnehmen, wenn die Zutat noch gar nicht dabei ist.
        final placeholder = sums['$key|'];
        if (placeholder != null) {
          placeholder.negligible =
              placeholder.negligible && requirement.negligible;
        } else if (!sums.values.any((sum) => sum.key == key)) {
          sums['$key|'] = IngredientSum(
            requirement.name,
            key,
            Units.piece,
            negligible: requirement.negligible,
          );
        }
        continue;
      }
      final base = IngredientMatcher.shoppingQuantity(
        amount.maximum,
        requirement.unit,
        key,
      );
      // An eine vorhandene Summe mit umrechenbarer Einheit anhängen.
      IngredientSum? target;
      for (final sum in sums.values) {
        if (sum.key != key || sum.quantity <= 0) continue;
        if (IngredientConversions.convert(1, base.unit, sum.unit, key) !=
            null) {
          target = sum;
          break;
        }
      }
      if (target == null) {
        final placeholder = sums.remove('$key|');
        target = sums['$key|${base.unit}'] = IngredientSum(
          placeholder?.name ?? requirement.name,
          key,
          base.unit,
        );
      }
      target.quantity += IngredientConversions.convert(
        base.value,
        base.unit,
        target.unit,
        key,
      )!;
    }
    return sums.values.toList();
  }

  /// Zutaten aller noch nicht gekochten Rezept-Einträge in [entries].
  ///
  /// Mengen gleicher Zutaten werden in der Grundeinheit summiert. Mit
  /// [subtractPantry] wird vorhandener Vorrat abgezogen (Ware mit
  /// überschrittenem Verbrauchsdatum zählt nicht). Grundvorrat und
  /// Artikel, die schon auf der Liste stehen, werden vorab abgewählt;
  /// Wasser erscheint gar nicht.
  static List<PlanShoppingLine> collect({
    required List<MealPlanEntry> entries,
    required Map<String, Recipe> recipes,
    required List<PantryItem> pantry,
    required List<ShoppingItem> shopping,
    required Department Function(String name) departmentFor,
    bool subtractPantry = true,
    DateTime? today,
  }) {
    final day = ShelfLife.dateOnly(today ?? DateTime.now());
    final sums = sumRequirements([
      for (final entry in entries)
        if (!entry.cooked &&
            entry.recipeId != null &&
            recipes[entry.recipeId] != null)
          ...IngredientMatcher.requirements(
            recipes[entry.recipeId]!,
            entry.servings,
          ),
    ]);

    final lines = <PlanShoppingLine>[];
    for (final sum in sums) {
      final sameName = pantry
          .where((item) => IngredientMatcher.sameIngredient(item, sum.key))
          .toList();
      final onList = shopping.any(
        (item) => !item.completed && IngredientNames.key(item.name) == sum.key,
      );
      var reason = PlanLineReason.none;
      var quantity = sum.quantity;
      String? pantryText;
      if (sameName.any((item) => item.staple)) {
        reason = PlanLineReason.staple;
      } else if (subtractPantry) {
        var stock = 0.0;
        for (final item in sameName) {
          if (item.quantity <= 0 || ShelfLife.isUnsafe(item, day)) continue;
          if (sum.quantity <= 0) {
            stock += 1;
            continue;
          }
          stock +=
              IngredientConversions.convert(
                item.quantity,
                item.unit,
                sum.unit,
                sum.key,
              ) ??
              0;
        }
        if (stock > _epsilon) {
          pantryText = sum.quantity > 0
              ? Quantities.formatAmount(Amount(stock), sum.unit)
              : 'vorhanden';
          if (sum.quantity <= 0 || stock + _epsilon >= sum.quantity) {
            reason = PlanLineReason.inPantry;
          } else {
            quantity = sum.quantity - stock;
          }
        }
      }
      if (reason == PlanLineReason.none && onList) {
        reason = PlanLineReason.onList;
      }
      lines.add(
        PlanShoppingLine(
          name: sum.name,
          quantity: quantity > 0
              ? IngredientMatcher.roundUpForShopping(quantity)
              : 0,
          unit: sum.unit,
          department: departmentFor(sum.name),
          reason: reason,
          pantryText: pantryText,
        ),
      );
    }
    lines.sort((a, b) {
      final byDepartment = a.department.index.compareTo(b.department.index);
      if (byDepartment != 0) return byDepartment;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return lines;
  }
}
