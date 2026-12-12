import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_tab.dart';
import '../../app/theme/foodlog_colors.dart';
import '../../data/models/recipe.dart';
import '../../domain/cook_suggestions.dart';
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

/// Metazeile eines Kochvorschlags: „Alles da“, „Fehlt: Sahne, Lauch“ oder
/// bei mehr als [CookSuggestions.almostLimit] fehlenden Zutaten
/// „4 Zutaten fehlen“.
String cookableMeta(RecipeMatch match) {
  if (match.missing == 0) return 'Alles da';
  if (match.missing > CookSuggestions.almostLimit) {
    return '${match.missing} Zutaten fehlen';
  }
  final names = [for (final item in match.canShop) item.requirement.name];
  return 'Fehlt: ${names.join(', ')}';
}

/// „Was kann ich kochen?“: Rezepte, für die alles da ist, solche, bei denen
/// höchstens zwei Zutaten fehlen, und eingeklappt alle, für die mehr fehlt.
/// Der Abgleich liest nur.
class CookSuggestionsPage extends StatefulWidget {
  const CookSuggestionsPage({super.key});

  @override
  State<CookSuggestionsPage> createState() => _CookSuggestionsPageState();
}

class _CookSuggestionsPageState extends State<CookSuggestionsPage>
    with DataPage {
  CookSuggestions _suggestions = const CookSuggestions(
    ready: [],
    almost: [],
    more: [],
  );
  bool _hasPantry = false;
  Map<String, RecipePhoto> _covers = {};

  /// Ob „Dafür fehlt mehr“ aufgeklappt ist; `null` = Standard (nur
  /// aufgeklappt, wenn es keine besseren Treffer gibt).
  bool? _showMore;

  @override
  void readData() {
    final pantry = stores.pantry.getItems();
    _hasPantry = pantry.isNotEmpty;
    _suggestions = CookSuggestions.of(stores.recipes.getRecipes(), pantry);
    _covers = stores.recipes.coverPhotos();
  }

  void _openPantry() {
    final scope = AppScope.of(context);
    Navigator.of(context).popUntil((route) => route.isFirst);
    scope.openTab(AppTab.pantry);
  }

  @override
  Widget build(BuildContext context) {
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
        else if (!_hasPantry)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.kitchen_rounded,
              title: 'Noch kein Vorrat',
              text:
                  'Erfasse deinen Vorrat, dann siehst du hier, was du kochen '
                  'kannst.',
              actions: [
                FilledButton(
                  onPressed: _openPantry,
                  child: const Text('Zum Vorrat'),
                ),
              ],
            ),
          )
        else if (_suggestions.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.soup_kitchen_rounded,
              title: 'Gerade passt kein Rezept',
              text:
                  'Lege Rezepte mit Zutaten an oder prüfe Mengen und Daten '
                  'in deinem Vorrat.',
            ),
          )
        else
          SliverList.list(children: _groups()),
      ],
    );
  }

  List<Widget> _groups() {
    final CookSuggestions(:ready, :almost, :more) = _suggestions;
    final showMore = _showMore ?? (ready.isEmpty && almost.isEmpty);
    return [
      if (ready.isNotEmpty) ...[
        const GroupSectionTitle(title: 'Alles da'),
        SuggestionGroup(matches: ready, covers: _covers, stores: stores),
      ],
      if (almost.isNotEmpty) ...[
        const GroupSectionTitle(title: 'Fast alles da'),
        SuggestionGroup(matches: almost, covers: _covers, stores: stores),
      ],
      if (more.isNotEmpty) ...[
        GroupSectionTitle(
          title: 'Dafür fehlt mehr (${more.length})',
          trailing: IconButton(
            tooltip: showMore ? 'Einklappen' : 'Aufklappen',
            onPressed: () => setState(() => _showMore = !showMore),
            icon: Icon(
              showMore ? Icons.expand_less_rounded : Icons.expand_more_rounded,
            ),
          ),
        ),
        if (showMore)
          SuggestionGroup(matches: more, covers: _covers, stores: stores),
      ],
    ];
  }
}

/// Gruppe mit Kochvorschlägen; fehlt etwas, folgt der Zeile ein
/// Tonal-Button „Fehlendes einkaufen“.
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
                metaColor: match.missing == 0 ? colors.herb : null,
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
                    label: const Text(
                      'Fehlendes einkaufen',
                      semanticsLabel: 'Fehlendes auf die Einkaufsliste setzen',
                    ),
                  ),
                ),
            ],
          ),
        ?link,
      ],
    );
  }
}
