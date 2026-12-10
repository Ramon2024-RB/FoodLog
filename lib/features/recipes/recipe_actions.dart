import 'package:material_ui/material_ui.dart';

import '../../data/meal_plan_storage.dart';
import '../../data/models/recipe.dart';
import '../../data/recipe_storage.dart';
import '../../domain/german_dates.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/feedback.dart';
import '../common/stores.dart';
import '../cooking/cooking_mode_page.dart';
import '../meal_planner/plan_sheets.dart';
import 'recipe_detail_page.dart';
import 'recipe_search.dart';

/// Öffnet die Detailseite eines Rezepts. [servings] startet die Umrechnung
/// mit einer anderen Menge (z. B. geplanten Portionen); mit [planEntryId]
/// wird der Plan-Eintrag nach „Gekocht“ abgehakt.
Future<void> openRecipeDetail(
  BuildContext context,
  String recipeId, {
  int? servings,
  String? planEntryId,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => RecipeDetailPage(
        recipeId: recipeId,
        initialServings: servings,
        planEntryId: planEntryId,
      ),
    ),
  );
}

/// Startet den Kochmodus im Vollbild.
Future<void> startCookingMode(
  BuildContext context,
  Recipe recipe, {
  required int servings,
  String? planEntryId,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => CookingModePage(
        recipe: recipe,
        servings: servings,
        planEntryId: planEntryId,
      ),
    ),
  );
}

/// Löscht ohne Rückfrage (Wischen) und bietet „Rückgängig“ an. Die
/// Fotodateien werden erst entfernt, wenn „Rückgängig“ nicht mehr möglich
/// ist.
void deleteRecipeWithUndo(BuildContext context, Stores stores, Recipe recipe) {
  final RecipeDeletion? deletion;
  try {
    deletion = stores.recipes.deleteRecipeKeepingFiles(recipe.id);
  } on Object catch (error) {
    showFailure(
      context,
      'Das Rezept konnte nicht gelöscht werden. Bitte versuche es noch einmal.',
      error: error,
    );
    return;
  }
  if (deletion == null) return;
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger
      .showSnackBar(
        SnackBar(
          content: Text('„${recipe.title}“ gelöscht'),
          duration: const Duration(seconds: 4),
          persist: false,
          action: SnackBarAction(
            label: 'Rückgängig',
            onPressed: () {
              try {
                stores.recipes.restoreRecipe(deletion!);
              } on Object catch (error) {
                debugPrint('FoodLog: Rezept nicht wiederhergestellt – $error');
              }
            },
          ),
        ),
      )
      .closed
      .then((reason) {
        if (reason != SnackBarClosedReason.action) {
          stores.recipes.discardPhotoFiles(deletion!);
        }
      });
}

/// Fragt nach und löscht dann endgültig. Liefert `true`, wenn gelöscht.
Future<bool> confirmAndDeleteRecipe(
  BuildContext context,
  Stores stores,
  Recipe recipe,
) async {
  final confirmed = await confirmDialog(
    context,
    title: 'Rezept löschen?',
    message: 'Geplante Mahlzeiten bleiben mit dem Namen erhalten.',
    confirmLabel: 'Löschen',
    destructive: true,
  );
  if (!confirmed) return false;
  try {
    await stores.recipes.deleteRecipe(recipe.id);
    return true;
  } on Object catch (error) {
    if (context.mounted) {
      showFailure(
        context,
        'Das Rezept konnte nicht gelöscht werden. Bitte versuche es noch '
        'einmal.',
        error: error,
      );
    }
    return false;
  }
}

/// „In Ordner verschieben“: Auswahl genau eines Ordners oder keines.
Future<void> moveRecipeToFolder(
  BuildContext context,
  Stores stores,
  Recipe recipe,
) async {
  final folders = stores.recipes.getFolders();
  const none = '';
  final current = recipe.folderIds.isEmpty ? none : recipe.folderIds.first;
  final choice = await showOptionsSheet<String>(
    context,
    title: 'In Ordner verschieben',
    options: [
      SheetOption(
        value: none,
        label: 'Kein Ordner',
        icon: Icons.folder_off_rounded,
        selected: current == none,
      ),
      for (final (folder, _) in RecipeSearch.tree(folders))
        SheetOption(
          value: folder.id,
          label: RecipeSearch.folderPath(folder, folders),
          icon: Icons.folder_rounded,
          selected: current == folder.id,
        ),
    ],
  );
  if (choice == null || !context.mounted) return;
  try {
    stores.recipes.saveRecipe(
      recipe.copyWith(folderIds: choice == none ? const [] : [choice]),
    );
  } on Object catch (error) {
    showFailure(context, saveFailedText, error: error);
  }
}

/// „Zum Plan hinzufügen“: Tag und Mahlzeit wählen, mit „Ergibt“ planen.
Future<void> addRecipeToPlan(
  BuildContext context,
  Stores stores,
  Recipe recipe,
) async {
  final target = await showSlotPicker(context, title: 'Zum Plan hinzufügen');
  if (target == null || !context.mounted) return;
  final (day, slot) = target;
  final occupied = stores.plan
      .getEntries(day, day)
      .any((entry) => entry.slot == slot);
  if (occupied) {
    final choice = await askOccupied(
      context,
      day: day,
      slot: slot,
      allowSwap: false,
    );
    if (choice != MoveConflict.replace || !context.mounted) return;
  }
  try {
    stores.plan.assignRecipe(
      day,
      slot,
      recipe,
      recipe.yieldCount > 0 ? recipe.yieldCount : 1,
    );
    showMessage(
      context,
      '„${recipe.title}“ für ${GermanDates.longDay(day)}, ${slot.label} '
      'geplant',
    );
  } on Object catch (error) {
    showFailure(context, saveFailedText, error: error);
  }
}

/// Favorit setzen oder entfernen.
void toggleFavorite(BuildContext context, Stores stores, Recipe recipe) {
  try {
    stores.recipes.saveRecipe(recipe.copyWith(favorite: !recipe.favorite));
  } on Object catch (error) {
    showFailure(context, saveFailedText, error: error);
  }
}

/// Aktionen beim langen Drücken auf eine Rezeptzeile.
Future<void> showRecipeActions(
  BuildContext context,
  Stores stores,
  Recipe recipe,
) async {
  final action = await showOptionsSheet<String>(
    context,
    title: recipe.title,
    options: const [
      SheetOption(
        value: 'cook',
        label: 'Kochmodus',
        icon: Icons.play_arrow_rounded,
      ),
      SheetOption(
        value: 'plan',
        label: 'Zum Plan hinzufügen',
        icon: Icons.calendar_month_rounded,
      ),
      SheetOption(
        value: 'folder',
        label: 'In Ordner verschieben',
        icon: Icons.folder_rounded,
      ),
      SheetOption(
        value: 'delete',
        label: 'Löschen',
        icon: Icons.delete_outline_rounded,
        destructive: true,
      ),
    ],
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case 'cook':
      await startCookingMode(
        context,
        recipe,
        servings: recipe.yieldCount > 0 ? recipe.yieldCount : 1,
      );
    case 'plan':
      await addRecipeToPlan(context, stores, recipe);
    case 'folder':
      await moveRecipeToFolder(context, stores, recipe);
    case 'delete':
      await confirmAndDeleteRecipe(context, stores, recipe);
  }
}

/// Dialog „Neuer Ordner“. Liefert den neuen Ordner oder `null`.
Future<RecipeFolder?> createFolder(
  BuildContext context,
  Stores stores, {
  String? parentId,
}) async {
  final name = await textInputDialog(
    context,
    title: parentId == null ? 'Neuer Ordner' : 'Neuer Unterordner',
    label: 'Name',
    hint: 'z. B. Kuchen',
    confirmLabel: 'Anlegen',
  );
  if (name == null || !context.mounted) return null;
  final folder = RecipeFolder(
    id: DateTime.now().microsecondsSinceEpoch.toString(),
    name: name,
    parentId: parentId,
  );
  try {
    stores.recipes.saveFolder(folder);
    return folder;
  } on Object catch (error) {
    showFailure(
      context,
      saveFailedFor('Der Ordner', form: false),
      error: error,
    );
    return null;
  }
}

/// Ordner umbenennen.
Future<void> renameFolder(
  BuildContext context,
  Stores stores,
  RecipeFolder folder,
) async {
  final name = await textInputDialog(
    context,
    title: 'Ordner umbenennen',
    label: 'Name',
    initialValue: folder.name,
    confirmLabel: 'Speichern',
  );
  if (name == null || !context.mounted) return;
  try {
    stores.recipes.saveFolder(
      RecipeFolder(id: folder.id, name: name, parentId: folder.parentId),
    );
  } on Object catch (error) {
    showFailure(context, saveFailedFor('Der Ordner'), error: error);
  }
}

/// Ordner verschieben (in einen anderen Ordner oder auf die oberste Ebene).
Future<void> moveFolder(
  BuildContext context,
  Stores stores,
  RecipeFolder folder,
) async {
  final folders = stores.recipes.getFolders();
  // Der Ordner selbst und seine Unterordner scheiden als Ziel aus.
  final excluded = <String>{folder.id};
  var changed = true;
  while (changed) {
    changed = false;
    for (final candidate in folders) {
      if (candidate.parentId != null &&
          excluded.contains(candidate.parentId) &&
          excluded.add(candidate.id)) {
        changed = true;
      }
    }
  }
  const top = '';
  final choice = await showOptionsSheet<String>(
    context,
    title: 'Ordner verschieben',
    options: [
      SheetOption(
        value: top,
        label: 'Oberste Ebene',
        icon: Icons.folder_open_rounded,
        selected: folder.parentId == null,
      ),
      for (final (candidate, _) in RecipeSearch.tree(folders))
        if (!excluded.contains(candidate.id))
          SheetOption(
            value: candidate.id,
            label: RecipeSearch.folderPath(candidate, folders),
            icon: Icons.folder_rounded,
            selected: folder.parentId == candidate.id,
          ),
    ],
  );
  if (choice == null || !context.mounted) return;
  try {
    stores.recipes.moveFolder(folder, choice == top ? null : choice);
  } on Object catch (error) {
    showFailure(
      context,
      'Der Ordner konnte nicht verschoben werden. Bitte versuche es noch '
      'einmal.',
      error: error,
    );
  }
}

/// „Ordner löschen?“ – die Rezepte bleiben erhalten.
Future<bool> deleteFolder(
  BuildContext context,
  Stores stores,
  RecipeFolder folder,
) async {
  final confirmed = await confirmDialog(
    context,
    title: 'Ordner löschen?',
    message: 'Die Rezepte bleiben erhalten.',
    confirmLabel: 'Löschen',
    destructive: true,
  );
  if (!confirmed || !context.mounted) return false;
  try {
    stores.recipes.deleteFolder(folder);
    return true;
  } on Object catch (error) {
    showFailure(
      context,
      'Der Ordner konnte nicht gelöscht werden. Bitte versuche es noch '
      'einmal.',
      error: error,
    );
    return false;
  }
}

/// Aktionen für einen Ordner: Unterordner, Umbenennen, Verschieben, Löschen.
/// Liefert `true`, wenn der Ordner gelöscht wurde.
Future<bool> showFolderActions(
  BuildContext context,
  Stores stores,
  RecipeFolder folder,
) async {
  final action = await showOptionsSheet<String>(
    context,
    title: folder.name,
    options: const [
      SheetOption(
        value: 'sub',
        label: 'Neuer Unterordner',
        icon: Icons.create_new_folder_rounded,
      ),
      SheetOption(
        value: 'rename',
        label: 'Umbenennen',
        icon: Icons.edit_rounded,
      ),
      SheetOption(
        value: 'move',
        label: 'Verschieben …',
        icon: Icons.drive_file_move_rounded,
      ),
      SheetOption(
        value: 'delete',
        label: 'Ordner löschen',
        icon: Icons.delete_outline_rounded,
        destructive: true,
      ),
    ],
  );
  if (action == null || !context.mounted) return false;
  switch (action) {
    case 'sub':
      await createFolder(context, stores, parentId: folder.id);
    case 'rename':
      await renameFolder(context, stores, folder);
    case 'move':
      await moveFolder(context, stores, folder);
    case 'delete':
      return deleteFolder(context, stores, folder);
  }
  return false;
}
