import 'package:material_ui/material_ui.dart';

import '../../data/meal_plan_storage.dart';
import '../../data/models/meal_plan_entry.dart';
import '../../domain/german_dates.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/feedback.dart';
import '../common/stores.dart';
import '../cooking/cooked_flow.dart';
import '../recipes/recipe_actions.dart';
import 'plan_sheets.dart';

/// Öffnet das Rezept eines Eintrags mit den geplanten Portionen.
Future<void> openPlanEntry(
  BuildContext context,
  Stores stores,
  MealPlanEntry entry,
) async {
  final recipeId = entry.recipeId;
  if (recipeId == null) {
    await showPlanEntryActions(context, stores, entry);
    return;
  }
  await openRecipeDetail(
    context,
    recipeId,
    servings: entry.servings,
    planEntryId: entry.id,
  );
}

/// Startet den Kochmodus für einen geplanten Eintrag.
Future<void> cookPlanEntry(
  BuildContext context,
  Stores stores,
  MealPlanEntry entry,
) async {
  final recipe = entry.recipeId == null
      ? null
      : stores.recipes.getRecipe(entry.recipeId!);
  if (recipe == null) return;
  await startCookingMode(
    context,
    recipe,
    servings: entry.servings,
    planEntryId: entry.id,
  );
}

/// „Gekocht“: bei Rezepten mit Vorratsabzug, bei Freitext nur abhaken.
Future<void> markPlanEntryCooked(
  BuildContext context,
  Stores stores,
  MealPlanEntry entry,
) async {
  final recipe = entry.recipeId == null
      ? null
      : stores.recipes.getRecipe(entry.recipeId!);
  if (recipe != null) {
    await markCooked(
      context,
      recipe: recipe,
      servings: entry.servings,
      planEntryId: entry.id,
    );
    return;
  }
  try {
    stores.plan.setCooked(entry.id, true);
  } on Object catch (error) {
    showFailure(context, saveFailedText, error: error);
  }
}

/// Löscht ohne Rückfrage und bietet „Rückgängig“ an.
void deletePlanEntry(BuildContext context, Stores stores, MealPlanEntry entry) {
  try {
    stores.plan.delete(entry.id);
  } on Object catch (error) {
    showFailure(
      context,
      'Die Mahlzeit konnte nicht gelöscht werden. Bitte versuche es noch '
      'einmal.',
      error: error,
    );
    return;
  }
  showUndoMessage(
    context,
    '„${entry.title}“ entfernt',
    onUndo: () {
      try {
        stores.plan.restore(entry);
      } on Object catch (error) {
        debugPrint('FoodLog: Mahlzeit nicht wiederhergestellt – $error');
      }
    },
  );
}

/// „Verschieben …“: Ziel wählen, bei belegtem Platz tauschen oder ersetzen.
Future<void> movePlanEntry(
  BuildContext context,
  Stores stores,
  MealPlanEntry entry,
) async {
  final target = await showSlotPicker(
    context,
    title: 'Verschieben',
    current: (entry.date, entry.slot),
  );
  if (target == null || !context.mounted) return;
  final (day, slot) = target;
  var conflict = MoveConflict.replace;
  if (stores.plan.isOccupied(entry, day, slot)) {
    final choice = await askOccupied(context, day: day, slot: slot);
    if (choice == null || !context.mounted) return;
    conflict = choice;
  }
  try {
    stores.plan.move(entry, day, slot, conflict: conflict);
    showMessage(
      context,
      'Verschoben auf ${GermanDates.longDay(day)}, ${slot.label}',
    );
  } on Object catch (error) {
    showFailure(context, saveFailedText, error: error);
  }
}

/// „Menge ändern“ für einen Rezept-Eintrag (z. B. Portionen oder Bleche).
Future<void> changePlanServings(
  BuildContext context,
  Stores stores,
  MealPlanEntry entry,
) async {
  final recipe = entry.recipeId == null
      ? null
      : stores.recipes.getRecipe(entry.recipeId!);
  if (recipe == null) return;
  var value = entry.servings;
  final result = await showDialog<int>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('Menge ändern'),
        contentPadding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
        content: ServingsStepper(
          value: value,
          unit: recipe.yieldUnit,
          onChanged: (next) => setDialogState(() => value = next),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, value),
            child: const Text('Speichern'),
          ),
        ],
      ),
    ),
  );
  if (result == null || result == entry.servings || !context.mounted) return;
  try {
    stores.plan.setServings(entry.id, result);
  } on Object catch (error) {
    showFailure(context, saveFailedText, error: error);
  }
}

enum _EntryAction { open, cooked, notCooked, servings, move, delete }

/// Aktionen beim langen Drücken auf einen Eintrag im Essensplan.
Future<void> showPlanEntryActions(
  BuildContext context,
  Stores stores,
  MealPlanEntry entry,
) async {
  final hasRecipe =
      entry.recipeId != null &&
      stores.recipes.getRecipe(entry.recipeId!) != null;
  final action = await showOptionsSheet<_EntryAction>(
    context,
    title: entry.title,
    options: [
      if (hasRecipe)
        const SheetOption(
          value: _EntryAction.open,
          label: 'Rezept öffnen',
          icon: Icons.menu_book_rounded,
        ),
      if (entry.cooked)
        const SheetOption(
          value: _EntryAction.notCooked,
          label: 'Nicht gekocht',
          icon: Icons.radio_button_unchecked_rounded,
        )
      else
        const SheetOption(
          value: _EntryAction.cooked,
          label: 'Gekocht',
          icon: Icons.check_circle_rounded,
        ),
      if (hasRecipe)
        const SheetOption(
          value: _EntryAction.servings,
          label: 'Menge ändern',
          icon: Icons.people_rounded,
        ),
      const SheetOption(
        value: _EntryAction.move,
        label: 'Verschieben …',
        icon: Icons.swap_vert_rounded,
      ),
      const SheetOption(
        value: _EntryAction.delete,
        label: 'Löschen',
        icon: Icons.delete_outline_rounded,
        destructive: true,
      ),
    ],
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case _EntryAction.open:
      await openPlanEntry(context, stores, entry);
    case _EntryAction.cooked:
      await markPlanEntryCooked(context, stores, entry);
    case _EntryAction.notCooked:
      try {
        stores.plan.setCooked(entry.id, false);
      } on Object catch (error) {
        showFailure(context, saveFailedText, error: error);
      }
    case _EntryAction.servings:
      await changePlanServings(context, stores, entry);
    case _EntryAction.move:
      await movePlanEntry(context, stores, entry);
    case _EntryAction.delete:
      deletePlanEntry(context, stores, entry);
  }
}

enum _PlanChoice { recipe, text }

/// Leerer Platz: „Rezept wählen“ oder „Freitext eingeben“.
Future<void> planSlot(
  BuildContext context,
  Stores stores,
  DateTime day,
  MealSlot slot,
) async {
  final choice = await showOptionsSheet<_PlanChoice>(
    context,
    title: '${slot.label} am ${GermanDates.longDay(day)}',
    options: const [
      SheetOption(
        value: _PlanChoice.recipe,
        label: 'Rezept wählen',
        icon: Icons.menu_book_rounded,
      ),
      SheetOption(
        value: _PlanChoice.text,
        label: 'Freitext eingeben',
        icon: Icons.edit_note_rounded,
      ),
    ],
  );
  if (choice == null || !context.mounted) return;
  switch (choice) {
    case _PlanChoice.recipe:
      await showRecipePicker(context, stores: stores, day: day, slot: slot);
    case _PlanChoice.text:
      final text = await askFreeText(context);
      if (text == null || text.trim().isEmpty || !context.mounted) return;
      try {
        stores.plan.assignText(day, slot, text.trim());
      } on Object catch (error) {
        showFailure(context, saveFailedText, error: error);
      }
  }
}
