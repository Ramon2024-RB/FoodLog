import 'package:material_ui/material_ui.dart';

import '../../data/models/shopping_item.dart';
import '../../domain/ingredient_matcher.dart';
import '../../domain/quantity.dart';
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
