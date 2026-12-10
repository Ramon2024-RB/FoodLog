import 'package:material_ui/material_ui.dart';

import '../../data/models/pantry_item.dart';
import '../../data/models/recipe.dart';
import '../../data/pantry_storage.dart';
import '../../data/recipe_storage.dart';
import '../../data/shopping_storage.dart';
import '../../domain/ingredient_matcher.dart';
import '../../domain/quantity.dart';
import 'cooked_flow.dart';

// Abgleich zwischen bestehenden Rezepten und Vorräten. Alle Daten werden
// ausschließlich gelesen, bis fehlende Zutaten ausdrücklich zur
// Einkaufsliste hinzugefügt werden.

class CookSuggestionsPage extends StatefulWidget {
  const CookSuggestionsPage({super.key});

  @override
  State<CookSuggestionsPage> createState() => _CookSuggestionsPageState();
}

class _CookSuggestionsPageState extends State<CookSuggestionsPage> {
  final RecipeStorage _recipeStorage = RecipeStorage();
  final PantryStorage _pantryStorage = PantryStorage();
  final ShoppingStorage _shoppingStorage = ShoppingStorage();

  List<Recipe> _recipes = [];
  List<PantryItem> _pantry = [];
  bool _loading = true;
  String? _error;
  String _filter = 'all';
  bool _showOnlyFavorites = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      await _recipeStorage.initialize();
      await _pantryStorage.initialize();
      await _shoppingStorage.initialize();
      if (!mounted) return;
      final recipes = _recipeStorage.getRecipes();
      final pantry = _pantryStorage.getItems();
      if (!mounted) return;
      setState(() {
        _recipes = recipes;
        _pantry = pantry;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  List<RecipeMatch> get _matches {
    final matches = _recipes
        .map(
          (recipe) => IngredientMatcher.match(
            recipe,
            _pantry,
            recipe.yieldCount > 0 ? recipe.yieldCount : 1,
          ),
        )
        .where((match) => !_showOnlyFavorites || match.recipe.favorite)
        .where((match) {
          switch (_filter) {
            case 'ready':
              return match.ready;
            case 'almost':
              return !match.ready && match.missing > 0 && match.missing <= 2;
            case 'verify':
              return match.verify > 0;
            default:
              return true;
          }
        })
        .toList();

    matches.sort((a, b) {
      if (a.ingredients.isEmpty != b.ingredients.isEmpty) {
        return a.ingredients.isEmpty ? 1 : -1;
      }
      final byMissing = a.missing.compareTo(b.missing);
      if (byMissing != 0) return byMissing;
      final byVerify = a.verify.compareTo(b.verify);
      if (byVerify != 0) return byVerify;
      final byAvailable = b.available.compareTo(a.available);
      if (byAvailable != 0) return byAvailable;
      return a.recipe.title.toLowerCase().compareTo(
        b.recipe.title.toLowerCase(),
      );
    });
    return matches;
  }

  String _matchSubtitle(RecipeMatch match) {
    if (match.ingredients.isEmpty) return 'Noch keine Zutaten im Rezept';
    if (match.ready) return 'Alle Zutaten in ausreichender Menge vorhanden';
    if (match.missing == 0) return 'Mengen oder Einheiten bitte prüfen';
    return '${match.missing} fehlen · ${match.verify} zu prüfen';
  }

  Color _matchColor(RecipeMatch match, ColorScheme colors) {
    if (match.ready) return colors.primary;
    if (match.missing == 0) return colors.tertiary;
    return colors.error;
  }

  Widget _cover(Recipe recipe, {double? height}) {
    final photo = _recipeStorage
        .getPhotos(recipe.id)
        .where((item) => item.isCover)
        .firstOrNull;
    if (photo == null) {
      return Container(
        height: height,
        color: Theme.of(context).colorScheme.primaryContainer,
        alignment: Alignment.center,
        child: Icon(
          Icons.restaurant_menu,
          size: 44,
          color: Theme.of(context).colorScheme.onPrimaryContainer,
        ),
      );
    }
    return Image.file(
      _recipeStorage.photoFile(photo),
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, error, stackTrace) => Container(
        height: height,
        alignment: Alignment.center,
        child: const Icon(Icons.broken_image_outlined, size: 40),
      ),
    );
  }

  Future<void> _addMissing(RecipeMatch match) async {
    if (match.canShop.isEmpty) return;

    // Gleiche Zutatenzeilen zusammenfassen, bevor Einkaufsmengen
    // gespeichert werden.
    final needs = match.shoppingNeeds();

    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Zum Einkauf hinzufügen?'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              const Text(
                'Die fehlenden Zutaten werden auf die Einkaufsliste übernommen:',
              ),
              const SizedBox(height: 10),
              ...needs.map(
                (item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    item.placeholder
                        ? '• ${item.name} (Menge bitte prüfen)'
                        : '• ${Quantities.formatStored(item.quantity, item.unit)} '
                              '${item.name}',
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Unklare Mengen werden ohne Mengenangabe übernommen. Bereits offene gleiche Artikel werden bei Bedarf auf die benötigte Mindestmenge erhöht, nie verringert.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hinzufügen'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;

    try {
      final result = _shoppingStorage.ensureAtLeast(needs);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${result.added} neu · ${result.raised} ergänzt · '
            '${result.unchanged} bereits vorhanden',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Einkaufsliste konnte nicht aktualisiert werden: $error',
          ),
        ),
      );
    }
  }

  // Vorratsabzug nach dem Kochen; danach Vorschläge neu berechnen.
  Future<void> _cooked(
    BuildContext sheetContext,
    Recipe recipe,
    int servings,
  ) async {
    final confirmed = await showCookedFlow(
      context,
      recipe: recipe,
      servings: servings,
    );
    if (!confirmed) return;
    if (sheetContext.mounted) Navigator.pop(sheetContext);
    await _reload();
  }

  void _showRecipe(RecipeMatch baseMatch) {
    var servings = baseMatch.servings;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, updateSheet) {
          final recipe = baseMatch.recipe;
          final match = IngredientMatcher.match(recipe, _pantry, servings);
          return FractionallySizedBox(
            heightFactor: 0.94,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
              children: [
                Text(
                  recipe.title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: _cover(recipe, height: 190),
                ),
                const SizedBox(height: 14),
                if (recipe.description.isNotEmpty) ...[
                  Text(recipe.description),
                  const SizedBox(height: 10),
                ],
                Wrap(
                  spacing: 8,
                  children: [
                    Chip(
                      avatar: const Icon(Icons.schedule_outlined, size: 18),
                      label: Text('${recipe.minutes} Min.'),
                    ),
                    Chip(
                      avatar: Icon(
                        match.ready
                            ? Icons.check_circle_outline
                            : Icons.inventory_2_outlined,
                        size: 18,
                      ),
                      label: Text(
                        match.ready ? 'Alles da' : '${match.missing} fehlen',
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Ergibt',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    IconButton(
                      onPressed: servings > 1
                          ? () => updateSheet(() => servings--)
                          : null,
                      tooltip: 'Verringern',
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text(
                      recipe.yieldUnit.format(servings),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    IconButton(
                      onPressed: servings < 99
                          ? () => updateSheet(() => servings++)
                          : null,
                      tooltip: 'Erhöhen',
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
                const Text(
                  'Vorratsmengen werden für die gewählte Menge verglichen.',
                ),
                const SizedBox(height: 20),
                Text(
                  'Zutatenabgleich',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                if (match.ingredients.isEmpty)
                  const Text('Dieses Rezept enthält noch keine Zutaten.'),
                ...match.ingredients.map((item) {
                  final state = item.state;
                  final IconData icon;
                  final Color color;
                  switch (state) {
                    case IngredientState.available:
                    case IngredientState.assumed:
                      icon = Icons.check_circle_outline;
                      color = Colors.green.shade700;
                    case IngredientState.verify:
                      icon = Icons.help_outline;
                      color = Colors.orange.shade800;
                    case IngredientState.missing:
                    case IngredientState.insufficient:
                      icon = Icons.error_outline;
                      color = Theme.of(context).colorScheme.error;
                  }
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(icon, color: color),
                    title: Text(item.displayNeeded),
                    subtitle: Text(item.note),
                  );
                }),
                const SizedBox(height: 14),
                if (match.canShop.isNotEmpty)
                  FilledButton.icon(
                    onPressed: () => _addMissing(match),
                    icon: const Icon(Icons.add_shopping_cart),
                    label: const Text('Fehlende Zutaten zum Einkauf'),
                  ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _cooked(sheetContext, recipe, servings),
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Gekocht'),
                ),
                if (match.verify > 0 ||
                    match.canShop.any((item) => item.shortfall == null))
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                      'Unklare Mengen kommen ohne Mengenangabe auf die Einkaufsliste. Bitte Angaben und Haltbarkeit vor dem Kochen kontrollieren.',
                    ),
                  ),
                const SizedBox(height: 24),
                Text(
                  'Zubereitung',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                if (recipe.steps.isEmpty)
                  const Text('Noch keine Schritte eingetragen.'),
                ...recipe.steps.asMap().entries.map(
                  (entry) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      radius: 16,
                      child: Text('${entry.key + 1}'),
                    ),
                    title: Text(entry.value),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _recipeCard(RecipeMatch match) {
    final colors = Theme.of(context).colorScheme;
    final statusColor = _matchColor(match, colors);
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showRecipe(match),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cover(match.recipe, height: 155),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    match.recipe.title,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _matchSubtitle(match),
                    style: TextStyle(color: statusColor),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Chip(
                        avatar: const Icon(Icons.schedule_outlined, size: 18),
                        label: Text('${match.recipe.minutes} Min.'),
                        visualDensity: VisualDensity.compact,
                      ),
                      Chip(
                        avatar: const Icon(Icons.people_outline, size: 18),
                        label: Text(
                          match.recipe.yieldUnit.format(match.servings),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      Chip(
                        avatar: Icon(
                          match.ready
                              ? Icons.check_circle_outline
                              : Icons.restaurant_menu,
                          size: 18,
                        ),
                        label: Text(
                          '${match.available}/${match.ingredients.length} sicher da',
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Was kann ich kochen?')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Die Rezeptvorschläge konnten nicht geladen werden.',
                ),
                const SizedBox(height: 12),
                SelectableText(_error!),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: _reload,
                  child: const Text('Erneut versuchen'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final matches = _matches;
    final totalReady = _recipes
        .where(
          (recipe) => IngredientMatcher.match(
            recipe,
            _pantry,
            recipe.yieldCount > 0 ? recipe.yieldCount : 1,
          ).ready,
        )
        .length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Was kann ich kochen?'),
        actions: [
          IconButton(
            tooltip: 'Vorrat und Rezepte neu einlesen',
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 36),
          children: [
            Text(
              'Kochen mit deinem Vorrat',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              '$totalReady von ${_recipes.length} Rezepten haben eindeutig ausreichend Zutaten.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            const Text(
              'Der Abgleich erkennt eindeutige Mengen und Einheiten. Unklare Zutaten werden markiert und nicht als sicher vorhanden gezählt.',
            ),
            const SizedBox(height: 16),
            if (_pantry.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const Icon(Icons.kitchen_outlined),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Dein Vorrat ist noch leer. Erfasse Lebensmittel unter „Vorrat“ und aktualisiere die Vorschläge.',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Alle'),
                  selected: _filter == 'all',
                  onSelected: (_) => setState(() => _filter = 'all'),
                ),
                ChoiceChip(
                  label: const Text('Alles vorhanden'),
                  selected: _filter == 'ready',
                  onSelected: (_) => setState(() => _filter = 'ready'),
                ),
                ChoiceChip(
                  label: const Text('Max. 2 fehlen'),
                  selected: _filter == 'almost',
                  onSelected: (_) => setState(() => _filter = 'almost'),
                ),
                ChoiceChip(
                  label: const Text('Bitte prüfen'),
                  selected: _filter == 'verify',
                  onSelected: (_) => setState(() => _filter = 'verify'),
                ),
                FilterChip(
                  label: const Text('Nur Favoriten'),
                  selected: _showOnlyFavorites,
                  onSelected: (value) =>
                      setState(() => _showOnlyFavorites = value),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              '${matches.length} Rezeptvorschläge',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            if (_recipes.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Text(
                    'Lege zuerst eigene Rezepte im Reiter „Rezepte“ an.',
                  ),
                ),
              )
            else if (matches.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: Text('Keine Rezepte für diesen Filter.')),
              )
            else
              ...matches.map(_recipeCard),
          ],
        ),
      ),
    );
  }
}
