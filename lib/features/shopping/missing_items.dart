import 'package:material_ui/material_ui.dart';

import '../../data/models/recipe.dart';
import '../../data/models/shopping_item.dart';
import '../../domain/ingredient_matcher.dart';
import '../../domain/quantity.dart';
import '../../domain/recipe_shopping.dart';
import '../../widgets/surface_group.dart';
import '../../widgets/feedback.dart';
import '../common/stores.dart';
import 'shopping_preview_sheet.dart';

/// „Fehlendes auf die Einkaufsliste“: zeigt die fehlenden Zutaten von
/// [match] als Vorschau mit Haken und übernimmt die gewählten.
Future<void> addMissingToShopping(
  BuildContext context,
  Stores stores,
  RecipeMatch match,
) async {
  final needs = match.shoppingNeeds();
  if (needs.isEmpty) {
    showMessage(context, 'Es fehlt nichts.');
    return;
  }
  final List<PreviewLine<ShoppingNeed>> lines;
  try {
    lines = [
      for (final need in needs)
        PreviewLine(
          name: need.name,
          quantityText: need.placeholder || need.quantity <= 0
              ? ''
              : Quantities.formatAmount(Amount(need.quantity), need.unit),
          department: stores.shopping.suggestDepartment(need.name),
          value: need,
        ),
    ];
  } on Object catch (error) {
    showFailure(
      context,
      'Die Einkaufsliste konnte nicht geladen werden. Bitte versuche es noch '
      'einmal.',
      error: error,
    );
    return;
  }
  final count = await showShoppingPreview<ShoppingNeed>(
    context,
    title: 'Auf die Einkaufsliste',
    lines: lines,
    onAdd: (selected) => stores.shopping.ensureAtLeast(selected),
  );
  if (count == null || !context.mounted) return;
  showMessage(
    context,
    count == 1 ? '1 Artikel hinzugefügt' : '$count Artikel hinzugefügt',
  );
}

/// „Alle Zutaten auf die Einkaufsliste“: zeigt alle Zutaten von [recipe]
/// für [servings] als Vorschau mit Haken, unabhängig vom Vorrat. Offene
/// gleiche Artikel werden um die Menge erhöht statt doppelt angelegt.
Future<void> addAllIngredientsToShopping(
  BuildContext context,
  Stores stores,
  Recipe recipe,
  int servings,
) async {
  final List<RecipeShoppingLine> lines;
  try {
    lines = RecipeShopping.allIngredients(
      recipe: recipe,
      servings: servings,
      shopping: stores.shopping.getItems(),
      departmentFor: stores.shopping.suggestDepartment,
    );
  } on Object catch (error) {
    showFailure(
      context,
      'Die Einkaufsliste konnte nicht geladen werden. Bitte versuche es noch '
      'einmal.',
      error: error,
    );
    return;
  }
  if (lines.isEmpty) {
    showMessage(context, 'Keine Zutaten zum Einkaufen.');
    return;
  }
  final count = await showShoppingPreview<RecipeShoppingLine>(
    context,
    title: 'Alle Zutaten',
    header: GroupFooter('Für ${recipe.yieldUnit.format(servings)}'),
    lines: [
      for (final line in lines)
        PreviewLine(
          name: line.name,
          quantityText: line.quantityText,
          department: line.department,
          subtitle: line.subtitle,
          selected: line.preselected,
          value: line,
        ),
    ],
    onAdd: (selected) =>
        stores.shopping.addAll([for (final line in selected) line.toNeed()]),
  );
  if (count == null || !context.mounted) return;
  showMessage(
    context,
    count == 1 ? '1 Artikel hinzugefügt' : '$count Artikel hinzugefügt',
  );
}
