import 'package:material_ui/material_ui.dart';

import '../../app/theme/foodlog_colors.dart';
import '../../data/models/pantry_item.dart';
import '../../data/models/recipe.dart';
import '../../domain/ingredient_matcher.dart';
import '../../widgets/buttons.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/feedback.dart';
import '../../widgets/large_title_scaffold.dart';
import '../../widgets/surface_group.dart';
import '../common/data_page.dart';
import '../common/recipe_widgets.dart';
import '../common/stores.dart';
import '../recipes/recipe_actions.dart';
import '../shopping/missing_items.dart';

/// Metazeile eines Kochvorschlags: „Alles da“ oder „Fehlt: Sahne, Lauch“.
String cookableMeta(RecipeMatch match) {
  if (match.missing == 0) return 'Alles da';
  final names = [for (final item in match.canShop) item.requirement.name];
  return 'Fehlt: ${names.join(', ')}';
}

/// „Was kann ich kochen?“: Rezepte, für die alles da ist, und solche, bei
/// denen höchstens zwei Zutaten fehlen. Der Abgleich liest nur.
class CookSuggestionsPage extends StatefulWidget {
  const CookSuggestionsPage({super.key});

  /// Höchstzahl fehlender Zutaten für „Fast alles da“.
  static const int almostLimit = 2;

  @override
  State<CookSuggestionsPage> createState() => _CookSuggestionsPageState();
}

class _CookSuggestionsPageState extends State<CookSuggestionsPage>
    with DataPage {
  List<Recipe> _recipes = [];
  List<PantryItem> _pantry = [];
  Map<String, RecipePhoto> _covers = {};

  @override
  void readData() {
    _recipes = stores.recipes.getRecipes();
    _pantry = stores.pantry.getItems();
    _covers = stores.recipes.coverPhotos();
  }

  List<RecipeMatch> _matches() {
    final matches = [
      for (final recipe in _recipes)
        IngredientMatcher.match(
          recipe,
          _pantry,
          recipe.yieldCount > 0 ? recipe.yieldCount : 1,
        ),
    ].where((match) => match.ingredients.isNotEmpty && match.verify == 0);
    return matches.toList()..sort((a, b) {
      final byMissing = a.missing.compareTo(b.missing);
      if (byMissing != 0) return byMissing;
      return a.recipe.title.toLowerCase().compareTo(
        b.recipe.title.toLowerCase(),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final matches = _matches();
    final ready = matches.where((match) => match.missing == 0).toList();
    final almost = matches
        .where(
          (match) =>
              match.missing > 0 &&
              match.missing <= CookSuggestionsPage.almostLimit,
        )
        .toList();

    return LargeTitleScaffold(
      title: 'Was kann ich kochen?',
      leading: const BackButton(),
      slivers: [
        if (loading)
          const SliverFillRemaining(
            child: Center(child: CircularProgressIndicator()),
          )
        else if (loadFailed)
          SliverFillRemaining(
            child: LoadErrorState(
              text: loadFailedFor('Die Kochvorschläge'),
              error: loadError,
              onRetry: retry,
            ),
          )
        else if (ready.isEmpty && almost.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.soup_kitchen_rounded,
              title: 'Gerade passt kein Rezept',
              text:
                  'Mit deinem Vorrat passt gerade kein Rezept. Erfasse mehr '
                  'Vorrat oder lege Rezepte an.',
            ),
          )
        else
          SliverList.list(
            children: [
              if (ready.isNotEmpty) ...[
                const GroupSectionTitle(title: 'Alles da'),
                SuggestionGroup(
                  matches: ready,
                  covers: _covers,
                  stores: stores,
                ),
              ],
              if (almost.isNotEmpty) ...[
                const GroupSectionTitle(title: 'Fast alles da'),
                SuggestionGroup(
                  matches: almost,
                  covers: _covers,
                  stores: stores,
                ),
              ],
            ],
          ),
      ],
    );
  }
}

/// Gruppe mit Kochvorschlägen; fehlt etwas, folgt der Zeile ein
/// Tonal-Button „Fehlendes auf die Einkaufsliste“.
class SuggestionGroup extends StatelessWidget {
  const SuggestionGroup({
    super.key,
    required this.matches,
    required this.covers,
    required this.stores,
    this.showShoppingButton = true,
    this.link,
  });

  final List<RecipeMatch> matches;
  final Map<String, RecipePhoto> covers;
  final Stores stores;
  final bool showShoppingButton;

  /// Link-Zeile als letzte Zeile der Gruppe, z. B. „Alle anzeigen“.
  final GroupLinkRow? link;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    return SurfaceGroup(
      dividerIndent: 84,
      children: [
        for (final match in matches)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RecipeRow(
                recipe: match.recipe,
                photo: covers[match.recipe.id] == null
                    ? null
                    : stores.recipes.photoFile(covers[match.recipe.id]!),
                meta: cookableMeta(match),
                metaColor: match.missing == 0 ? colors.primary : null,
                onTap: () => openRecipeDetail(context, match.recipe.id),
              ),
              if (showShoppingButton && match.missing > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(84, 0, 16, 12),
                  child: FilledButton.icon(
                    style: tonalButtonStyle(context),
                    onPressed: () =>
                        addMissingToShopping(context, stores, match),
                    icon: const Icon(Icons.add_shopping_cart_rounded),
                    label: const Text('Fehlendes auf die Einkaufsliste'),
                  ),
                ),
            ],
          ),
        ?link,
      ],
    );
  }
}
