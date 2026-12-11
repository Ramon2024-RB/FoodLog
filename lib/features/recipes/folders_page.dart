import 'package:material_ui/material_ui.dart';

import '../../data/models/recipe.dart';
import '../../widgets/buttons.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/feedback.dart';
import '../../widgets/large_title_scaffold.dart';
import '../../widgets/surface_group.dart';
import '../common/data_page.dart';
import 'recipe_actions.dart';
import 'recipe_search.dart';

/// Ordner verwalten: anlegen, umbenennen, verschieben, löschen.
class FoldersPage extends StatefulWidget {
  const FoldersPage({super.key});

  @override
  State<FoldersPage> createState() => _FoldersPageState();
}

class _FoldersPageState extends State<FoldersPage> with DataPage {
  List<RecipeFolder> _folders = [];
  List<Recipe> _recipes = [];

  @override
  void readData() {
    _folders = stores.recipes.getFolders();
    _recipes = stores.recipes.getRecipes();
  }

  int _countIn(String folderId) =>
      _recipes.where((recipe) => recipe.folderIds.contains(folderId)).length;

  Future<void> _add() async {
    await createFolder(context, stores);
  }

  @override
  Widget build(BuildContext context) {
    return LargeTitleScaffold(
      title: 'Rezeptordner',
      leading: const BackButton(),
      actions: [RoundAddButton(label: 'Neuer Ordner', onPressed: _add)],
      slivers: [
        if (loading)
          const SliverFillRemaining(
            child: Center(child: CircularProgressIndicator()),
          )
        else if (loadFailed)
          SliverFillRemaining(
            child: LoadErrorState(
              text: loadFailedFor('Die Ordner'),
              error: loadError,
              onRetry: retry,
            ),
          )
        else if (_folders.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.folder_rounded,
              title: 'Noch keine Ordner',
              text: 'Ordne deine Rezepte, z. B. nach „Backen“ oder „Schnell“.',
              actions: [
                FilledButton(
                  onPressed: _add,
                  child: const Text('Ordner anlegen'),
                ),
              ],
            ),
          )
        else
          SliverList.list(
            children: [
              const SizedBox(height: 8),
              SurfaceGroup(
                children: [
                  for (final (folder, depth) in RecipeSearch.tree(_folders))
                    Padding(
                      padding: EdgeInsets.only(left: 16.0 * depth),
                      child: GroupRow(
                        icon: depth == 0
                            ? Icons.folder_rounded
                            : Icons.subdirectory_arrow_right_rounded,
                        title: folder.name,
                        value: '${_countIn(folder.id)}',
                        onTap: () => showFolderActions(context, stores, folder),
                      ),
                    ),
                ],
              ),
              const GroupFooter(
                'Tippe auf einen Ordner, um ihn umzubenennen, zu verschieben '
                'oder zu löschen. Die Rezepte bleiben beim Löschen erhalten.',
              ),
            ],
          ),
      ],
    );
  }
}
