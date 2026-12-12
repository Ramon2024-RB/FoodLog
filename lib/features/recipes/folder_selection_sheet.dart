import 'package:material_ui/material_ui.dart';

import '../../app/theme/foodlog_colors.dart';
import '../../data/models/recipe.dart';
import '../../widgets/keyboard.dart';
import 'recipe_search.dart';

/// Mehrfachauswahl der Ordner eines Rezepts: Tippen setzt oder entfernt den
/// Haken, „Fertig“ übernimmt. Liefert die gewählten Ordner-IDs in
/// Baumreihenfolge oder `null`, wenn das Sheet ohne „Fertig“ geschlossen
/// wurde. Ein Rezept kann in mehreren Ordnern liegen.
Future<List<String>?> showFolderSelection(
  BuildContext context, {
  required List<RecipeFolder> folders,
  required List<String> selected,
}) {
  dismissKeyboard();
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _FolderSelection(folders: folders, initial: selected),
  );
}

class _FolderSelection extends StatefulWidget {
  const _FolderSelection({required this.folders, required this.initial});

  final List<RecipeFolder> folders;
  final List<String> initial;

  @override
  State<_FolderSelection> createState() => _FolderSelectionState();
}

class _FolderSelectionState extends State<_FolderSelection> {
  late final Set<String> _selected = {...widget.initial};

  List<String> _result() {
    final tree = RecipeSearch.tree(widget.folders);
    final known = {for (final (folder, _) in tree) folder.id};
    return [
      for (final (folder, _) in tree)
        if (_selected.contains(folder.id)) folder.id,
      // Zuordnungen zu Ordnern, die hier nicht vorkommen, bleiben erhalten.
      for (final id in widget.initial)
        if (!known.contains(id)) id,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);
    final tree = RecipeSearch.tree(widget.folders);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Semantics(
              header: true,
              child: Text('Ordner', style: theme.textTheme.headlineSmall),
            ),
          ),
          if (tree.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Text(
                'Noch keine Ordner. Lege sie unter „Rezepte“ mit „Neuer Ordner“ an.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.inkSecondary,
                ),
              ),
            ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final (folder, _) in tree)
                  Semantics(
                    checked: _selected.contains(folder.id),
                    child: ListTile(
                      minTileHeight: 56,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                      ),
                      leading: Icon(
                        Icons.folder_rounded,
                        color: colors.primary,
                      ),
                      title: Text(
                        RecipeSearch.folderPath(folder, widget.folders),
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: _selected.contains(folder.id)
                              ? FontWeight.w700
                              : null,
                        ),
                      ),
                      trailing: _selected.contains(folder.id)
                          ? Icon(Icons.check_rounded, color: colors.primary)
                          : null,
                      onTap: () => setState(() {
                        if (!_selected.remove(folder.id)) {
                          _selected.add(folder.id);
                        }
                      }),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              MediaQuery.paddingOf(context).bottom + 12,
            ),
            child: FilledButton(
              onPressed: () => Navigator.pop(context, _result()),
              child: const Text('Fertig'),
            ),
          ),
        ],
      ),
    );
  }
}
