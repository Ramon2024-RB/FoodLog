import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/recipe.dart';
import '../../widgets/surface_group.dart';
import '../../widgets/swipe_row.dart';
import '../common/recipe_widgets.dart';
import '../common/stores.dart';
import 'recipe_actions.dart';

/// Gruppe von Rezeptzeilen mit Antippen (Detail), langem Drücken
/// (Aktionen) und Wischen zum Löschen.
class RecipeGroup extends StatelessWidget {
  const RecipeGroup({
    super.key,
    required this.recipes,
    required this.covers,
    required this.stores,
    required this.onDeleted,
  });

  final List<Recipe> recipes;
  final Map<String, RecipePhoto> covers;
  final Stores stores;

  /// Wird direkt nach dem Löschen aufgerufen, damit die Liste die Zeile
  /// sofort entfernt.
  final VoidCallback onDeleted;

  @override
  Widget build(BuildContext context) {
    return SurfaceGroup(
      dividerIndent: 84,
      children: [
        for (final recipe in recipes)
          SwipeRow(
            key: ValueKey('recipe-${recipe.id}'),
            onDelete: () {
              deleteRecipeWithUndo(context, stores, recipe);
              onDeleted();
            },
            child: RecipeRow(
              recipe: recipe,
              photo: covers[recipe.id] == null
                  ? null
                  : stores.recipes.photoFile(covers[recipe.id]!),
              onTap: () => openRecipeDetail(context, recipe.id),
              onLongPress: () => showRecipeActions(context, stores, recipe),
              actions: {
                const CustomSemanticsAction(label: 'Aktionen'): () =>
                    showRecipeActions(context, stores, recipe),
                const CustomSemanticsAction(label: 'Löschen'): () {
                  deleteRecipeWithUndo(context, stores, recipe);
                  onDeleted();
                },
              },
            ),
          ),
      ],
    );
  }
}
