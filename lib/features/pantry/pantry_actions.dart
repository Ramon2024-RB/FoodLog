import 'package:material_ui/material_ui.dart';

import '../../data/models/pantry_item.dart';
import '../../data/pantry_storage.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/feedback.dart';
import '../common/stores.dart';
import 'pantry_editor_sheet.dart';

/// „Aufgebraucht“ mit „Rückgängig“. Grundvorrat bleibt mit Menge 0 stehen
/// und kommt auf die Einkaufsliste.
void useUpPantryItem(BuildContext context, Stores stores, PantryItem item) {
  final UseUpResult result;
  try {
    result = stores.pantry.useUp(item);
  } on Object catch (error) {
    showFailure(context, saveFailedText, error: error);
    return;
  }
  showUndoMessage(
    context,
    result.addedToShoppingList
        ? 'Auf die Einkaufsliste gesetzt'
        : '„${item.name}“ aufgebraucht',
    onUndo: () {
      try {
        stores.pantry.undoUseUp(result);
      } on Object catch (error) {
        debugPrint('FoodLog: Vorrat nicht wiederhergestellt – $error');
      }
    },
  );
}

/// Löscht ohne Rückfrage und bietet „Rückgängig“ an.
void deletePantryItem(BuildContext context, Stores stores, PantryItem item) {
  try {
    stores.pantry.delete(item.id);
  } on Object catch (error) {
    showFailure(
      context,
      'Der Artikel konnte nicht gelöscht werden. Bitte versuche es noch '
      'einmal.',
      error: error,
    );
    return;
  }
  showUndoMessage(
    context,
    '„${item.name}“ gelöscht',
    onUndo: () {
      try {
        stores.pantry.restore(item);
      } on Object catch (error) {
        debugPrint('FoodLog: Vorrat nicht wiederhergestellt – $error');
      }
    },
  );
}

/// Setzt oder entfernt „Immer im Haus“.
void setPantryStaple(
  BuildContext context,
  Stores stores,
  PantryItem item,
  bool staple,
) {
  try {
    stores.pantry.setStaple(item, staple);
  } on Object catch (error) {
    showFailure(context, saveFailedText, error: error);
  }
}

enum _PantryAction { edit, useUp, staple, delete }

/// Aktionen beim langen Drücken auf eine Vorratszeile.
Future<void> showPantryActions(
  BuildContext context,
  Stores stores,
  PantryItem item,
) async {
  final action = await showOptionsSheet<_PantryAction>(
    context,
    title: item.name,
    options: [
      const SheetOption(
        value: _PantryAction.edit,
        label: 'Bearbeiten',
        icon: Icons.edit_rounded,
      ),
      if (item.quantity > 0)
        const SheetOption(
          value: _PantryAction.useUp,
          label: 'Aufgebraucht',
          icon: Icons.check_circle_rounded,
        ),
      SheetOption(
        value: _PantryAction.staple,
        label: item.staple ? 'Nicht mehr immer im Haus' : 'Immer im Haus',
        icon: Icons.push_pin_rounded,
      ),
      const SheetOption(
        value: _PantryAction.delete,
        label: 'Löschen',
        icon: Icons.delete_outline_rounded,
        destructive: true,
      ),
    ],
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case _PantryAction.edit:
      await showPantryEditor(context, stores: stores, item: item);
    case _PantryAction.useUp:
      useUpPantryItem(context, stores, item);
    case _PantryAction.staple:
      setPantryStaple(context, stores, item, !item.staple);
    case _PantryAction.delete:
      deletePantryItem(context, stores, item);
  }
}
