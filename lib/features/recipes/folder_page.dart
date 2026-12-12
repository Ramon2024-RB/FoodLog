import 'package:material_ui/material_ui.dart';

import '../../data/models/recipe.dart';
import '../../widgets/buttons.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/feedback.dart';
import '../../widgets/large_title_scaffold.dart';
import '../../widgets/surface_group.dart';
import '../common/data_page.dart';
import 'import/recipe_import.dart';
import 'recipe_actions.dart';
import 'recipe_list.dart';

/// Welche Rezepte eine Ordnerseite zeigt.
class FolderFilter {
  const FolderFilter.all() : folderId = null, favorites = false;
  const FolderFilter.favorites() : folderId = null, favorites = true;
  const FolderFilter.folder(String this.folderId) : favorites = false;

  final String? folderId;
  final bool favorites;
}

/// Eigene Seite für einen Ordner, „Alle Rezepte“ oder „Favoriten“.
class FolderPage extends StatefulWidget {
  const FolderPage({super.key, required this.filter});

  final FolderFilter filter;

  @override
  State<FolderPage> createState() => _FolderPageState();
}

class _FolderPageState extends State<FolderPage> with DataPage {
  List<Recipe> _recipes = [];
  List<RecipeFolder> _folders = [];
  Map<String, RecipePhoto> _covers = {};

  @override
  void readData() {
    _recipes = stores.recipes.getRecipes();
    _folders = stores.recipes.getFolders();
    _covers = stores.recipes.coverPhotos();
  }

  RecipeFolder? get _folder {
    final id = widget.filter.folderId;
    if (id == null) return null;
    return _folders.where((folder) => folder.id == id).firstOrNull;
  }

  String get _title {
    if (widget.filter.favorites) return 'Favoriten';
    if (widget.filter.folderId == null) return 'Alle Rezepte';
    return _folder?.name ?? 'Ordner';
  }

  List<Recipe> get _visible {
    final filter = widget.filter;
    if (filter.favorites) {
      return _recipes.where((recipe) => recipe.favorite).toList();
    }
    final id = filter.folderId;
    if (id == null) return _recipes;
    return _recipes.where((recipe) => recipe.folderIds.contains(id)).toList();
  }

  Future<void> _addRecipe() => showAddRecipeOptions(
    context,
    stores: stores,
    folderId: widget.filter.folderId,
    favorite: widget.filter.favorites,
  );

  Future<void> _folderActions(RecipeFolder folder) async {
    final deleted = await showFolderActions(context, stores, folder);
    if (deleted && mounted && folder.id == widget.filter.folderId) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final folder = _folder;
    final subfolders =
        folder == null
              ? <RecipeFolder>[]
              : _folders.where((item) => item.parentId == folder.id).toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    final recipes = _visible;

    return LargeTitleScaffold(
      title: _title,
      leading: const BackButton(),
      actions: [
        if (folder != null)
          IconButton(
            tooltip: 'Ordneraktionen',
            icon: const Icon(Icons.more_horiz_rounded),
            onPressed: () => _folderActions(folder),
          ),
        RoundAddButton(label: 'Rezept hinzufügen', onPressed: _addRecipe),
      ],
      slivers: [
        if (loading)
          const SliverFillRemaining(
            child: Center(child: CircularProgressIndicator()),
          )
        else if (loadFailed)
          SliverFillRemaining(
            child: LoadErrorState(
              text: loadFailedFor('Die Rezepte'),
              error: loadError,
              onRetry: retry,
            ),
          )
        else if (recipes.isEmpty && subfolders.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: widget.filter.favorites
                ? const EmptyState(
                    icon: Icons.favorite_rounded,
                    title: 'Noch keine Favoriten',
                    text: 'Markiere Rezepte in der Rezeptansicht als Favorit.',
                  )
                : const EmptyState(
                    icon: Icons.folder_rounded,
                    title: 'Noch keine Rezepte in diesem Ordner',
                    text: 'Lege ein Rezept an oder verschiebe eins hierher.',
                  ),
          )
        else
          SliverList.list(
            children: [
              if (subfolders.isNotEmpty) ...[
                const GroupSectionTitle(title: 'Ordner'),
                SurfaceGroup(
                  children: [
                    for (final sub in subfolders)
                      GroupRow(
                        icon: Icons.folder_rounded,
                        title: sub.name,
                        value:
                            '${_recipes.where((recipe) => recipe.folderIds.contains(sub.id)).length}',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                FolderPage(filter: FolderFilter.folder(sub.id)),
                          ),
                        ),
                        onLongPress: () =>
                            showFolderActions(context, stores, sub),
                      ),
                  ],
                ),
              ],
              if (recipes.isNotEmpty) ...[
                const GroupSectionTitle(title: 'Rezepte'),
                RecipeGroup(
                  recipes: recipes,
                  covers: _covers,
                  stores: stores,
                  onDeleted: refresh,
                ),
              ],
            ],
          ),
      ],
    );
  }
}
