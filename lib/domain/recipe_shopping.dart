/// „Alle Zutaten auf die Einkaufsliste“: alle Zutaten eines Rezepts für die
/// eingestellte Menge, unabhängig vom Vorrat.
library;

import '../data/models/recipe.dart';
import '../data/models/shopping_item.dart';
import 'departments.dart';
import 'ingredient_matcher.dart';
import 'ingredient_names.dart';
import 'plan_shopping.dart';
import 'quantity.dart';

class RecipeShoppingLine {
  RecipeShoppingLine({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.department,
    required this.negligible,
    required this.onList,
  });

  final String name;

  /// Menge in Grundeinheit; 0 = ohne Mengenangabe.
  final double quantity;
  final String unit;
  final Department department;

  /// Prise oder „nach Geschmack“: vorab abgewählt.
  final bool negligible;

  /// Steht schon offen auf der Einkaufsliste; die Menge wird dort ergänzt.
  final bool onList;

  /// Haken in der Vorschau; Kleinstmengen sind vorab abgewählt.
  bool get preselected => !negligible;

  String get quantityText =>
      quantity > 0 ? Quantities.formatAmount(Amount(quantity), unit) : '';

  /// Untertitel in der Vorschau.
  String? get subtitle {
    if (negligible) return 'Nach Geschmack';
    if (!onList) return null;
    return quantity > 0
        ? 'Steht schon drauf – Menge wird erhöht'
        : 'Steht schon drauf';
  }

  ShoppingNeed toNeed() => ShoppingNeed(
    name: name,
    quantity: quantity,
    unit: unit,
    placeholder: quantity <= 0,
  );
}

abstract final class RecipeShopping {
  /// Alle Zutaten von [recipe] für [servings], zusammengefasst und auf
  /// ganze Einkaufsmengen aufgerundet. Wasser erscheint nicht. Sortiert
  /// nach Abteilung, dann Name.
  static List<RecipeShoppingLine> allIngredients({
    required Recipe recipe,
    required int servings,
    required List<ShoppingItem> shopping,
    required Department Function(String name) departmentFor,
  }) {
    final openKeys = {
      for (final item in shopping)
        if (!item.completed) IngredientNames.key(item.name),
    };
    final lines = [
      for (final sum in PlanShopping.sumRequirements(
        IngredientMatcher.requirements(recipe, servings),
      ))
        RecipeShoppingLine(
          name: sum.name,
          quantity: sum.quantity > 0
              ? IngredientMatcher.roundUpForShopping(sum.quantity)
              : 0,
          unit: sum.unit,
          department: departmentFor(sum.name),
          negligible: sum.negligible,
          onList: openKeys.contains(sum.key),
        ),
    ];
    lines.sort((a, b) {
      final byDepartment = a.department.index.compareTo(b.department.index);
      if (byDepartment != 0) return byDepartment;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return lines;
  }
}
