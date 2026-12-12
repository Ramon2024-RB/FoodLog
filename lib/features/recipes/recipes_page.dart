import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../data/models/recipe.dart';
import '../../domain/cook_suggestions.dart';
import '../../widgets/buttons.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/feedback.dart';
import '../../widgets/large_title_scaffold.dart';
import '../../widgets/search_field.dart';
import '../../widgets/surface_group.dart';
import '../common/data_page.dart';
import '../cooking/cook_suggestions_page.dart';
import 'folder_page.dart';
import 'import/recipe_image_reader.dart';
import 'import/recipe_import.dart';
import 'recipe_actions.dart';
import 'recipe_editor_sheet.dart';
import 'recipe_list.dart';
import 'recipe_search.dart';

/// Tab „Rezepte“: Ordner, zuletzt geändert und Suche.
class RecipesPage extends StatefulWidget {
  const RecipesPage({super.key, required this.scrollController});

  final ScrollController scrollController;

  @override
  State<RecipesPage> createState() => _RecipesPageState();
}

class _RecipesPageState extends State<RecipesPage> with DataPage {
  final TextEditingController _search = TextEditingController();
  List<Recipe> _recipes = [];
  List<RecipeFolder> _folders = [];
  Map<String, RecipePhoto> _covers = {};
  bool _hasPantry = false;
  CookSuggestions? _suggestions;

  /// Bildquellen der Übernahme, die das Gerät anbietet (nur iOS); ohne
  /// Texterkennung leer, dann fehlen Foto und Scan.
  Set<RecipeImageSource> _imageSources = const {};
  bool _readerChecked = false;

  static const int _recentCount = 5;

  @override
  void readData() {
    _recipes = stores.recipes.getRecipes();
    _folders = stores.recipes.getFolders();
    _covers = stores.recipes.coverPhotos();
    final pantry = stores.pantry.getItems();
    _hasPantry = pantry.isNotEmpty;
    _suggestions = _recipes.isEmpty || !_hasPantry
        ? null
        : CookSuggestions.of(_recipes, pantry);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_readerChecked) return;
    _readerChecked = true;
    _checkReader(AppScope.of(context).recipeImageReader);
  }

  Future<void> _checkReader(RecipeImageReader reader) async {
    final sources = await reader.availableSources();
    if (mounted) setState(() => _imageSources = sources);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Zuletzt angelegte oder bearbeitete Rezepte; ohne Verlauf die neuesten.
  List<Recipe> _recent() {
    final byId = {for (final recipe in _recipes) recipe.id: recipe};
    final recentIds = AppScope.of(context).settings.recentRecipeIds;
    final result = [
      for (final id in recentIds)
        if (byId[id] != null) byId[id]!,
    ];
    final rest =
        _recipes.where((recipe) => !recentIds.contains(recipe.id)).toList()
          ..sort((a, b) => b.id.compareTo(a.id));
    return [...result, ...rest].take(_recentCount).toList();
  }

  int _countIn(String folderId) =>
      _recipes.where((recipe) => recipe.folderIds.contains(folderId)).length;

  void _openFolder(FolderFilter filter) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => FolderPage(filter: filter)));
  }

  void _openSuggestions() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const CookSuggestionsPage()),
    );
  }

  /// Untertitel des Einstiegs „Was kann ich kochen?“.
  String _suggestionsSubtitle() {
    final suggestions = _suggestions;
    if (!_hasPantry || suggestions == null) {
      return 'Erfasse deinen Vorrat, dann siehst du es hier.';
    }
    final ready = suggestions.ready.length;
    if (ready > 0) {
      return ready == 1
          ? '1 Rezept mit allem da'
          : '$ready Rezepte mit allem da';
    }
    final almost = suggestions.almost.length;
    if (almost > 0) {
      return almost == 1
          ? 'Bei 1 Rezept fehlt nur wenig'
          : 'Bei $almost Rezepten fehlt nur wenig';
    }
    return 'Sieh nach, was dir noch fehlt';
  }

  Future<void> _newRecipe() async {
    await showRecipeEditor(context, stores: stores);
  }

  Future<void> _addRecipe() =>
      showAddRecipeOptions(context, stores: stores, sources: _imageSources);

  @override
  Widget build(BuildContext context) {
    return LargeTitleScaffold(
      title: 'Rezepte',
      controller: widget.scrollController,
      actions: [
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
        else if (_recipes.isEmpty && _folders.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.menu_book_rounded,
              title: 'Noch keine Rezepte',
              text: 'Sammle deine Lieblingsgerichte an einem Ort.',
              actions: [
                FilledButton(
                  onPressed: _newRecipe,
                  child: const Text('Rezept anlegen'),
                ),
                const SizedBox(height: 8),
                if (_imageSources.contains(RecipeImageSource.documentScan))
                  TextButton.icon(
                    onPressed: () => importRecipeFromImages(
                      context,
                      stores: stores,
                      source: RecipeImageSource.documentScan,
                    ),
                    icon: const Icon(Icons.document_scanner_rounded),
                    label: const Text('Kochbuchseite scannen'),
                  ),
                if (_imageSources.contains(RecipeImageSource.photoLibrary))
                  TextButton.icon(
                    onPressed: () => importRecipeFromImages(
                      context,
                      stores: stores,
                      source: RecipeImageSource.photoLibrary,
                    ),
                    icon: const Icon(Icons.photo_library_rounded),
                    label: const Text('Aus Foto oder Screenshot'),
                  ),
                TextButton.icon(
                  onPressed: () =>
                      importRecipeFromText(context, stores: stores),
                  icon: const Icon(Icons.content_paste_rounded),
                  label: const Text('Text einfügen'),
                ),
              ],
            ),
          )
        else
          SliverList.list(children: _content()),
      ],
    );
  }

  List<Widget> _content() {
    final query = _search.text.trim();
    final search = SearchField(
      controller: _search,
      hintText: 'Rezepte oder Zutaten suchen',
      onChanged: (_) => setState(() {}),
    );
    if (query.isNotEmpty) {
      final matches = RecipeSearch.filter(_recipes, query);
      return [
        search,
        if (matches.isEmpty)
          NoResultsState(query: query)
        else ...[
          const GroupSectionTitle(title: 'Treffer'),
          RecipeGroup(
            recipes: matches,
            covers: _covers,
            stores: stores,
            onDeleted: refresh,
          ),
        ],
      ];
    }
    final topFolders =
        _folders.where((folder) => folder.parentId == null).toList()..sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
    final recent = _recent();
    return [
      search,
      // Einstieg zu den Kochvorschlägen, nur wenn es Rezepte gibt.
      if (_recipes.isNotEmpty) ...[
        const SizedBox(height: 12),
        SurfaceGroup(
          children: [
            GroupRow(
              icon: Icons.eco_rounded,
              title: 'Was kann ich kochen?',
              subtitle: _suggestionsSubtitle(),
              onTap: _openSuggestions,
            ),
          ],
        ),
      ],
      const GroupSectionTitle(title: 'Ordner'),
      SurfaceGroup(
        children: [
          GroupRow(
            icon: Icons.menu_book_rounded,
            title: 'Alle Rezepte',
            value: '${_recipes.length}',
            onTap: () => _openFolder(const FolderFilter.all()),
          ),
          GroupRow(
            icon: Icons.favorite_rounded,
            title: 'Favoriten',
            value: '${_recipes.where((recipe) => recipe.favorite).length}',
            onTap: () => _openFolder(const FolderFilter.favorites()),
          ),
          for (final folder in topFolders)
            GroupRow(
              icon: Icons.folder_rounded,
              title: folder.name,
              value: '${_countIn(folder.id)}',
              onTap: () => _openFolder(FolderFilter.folder(folder.id)),
              onLongPress: () => showFolderActions(context, stores, folder),
            ),
          GroupRow(
            icon: Icons.create_new_folder_rounded,
            title: 'Neuer Ordner',
            showChevron: false,
            onTap: () => createFolder(context, stores),
          ),
        ],
      ),
      if (recent.isNotEmpty) ...[
        const GroupSectionTitle(title: 'Zuletzt geändert'),
        RecipeGroup(
          recipes: recent,
          covers: _covers,
          stores: stores,
          onDeleted: refresh,
        ),
      ],
    ];
  }
}
