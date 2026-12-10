import 'package:material_ui/material_ui.dart';

import '../../app/app_tab.dart';
import '../../data/meal_plan_storage.dart';
import '../../data/models/meal_plan_entry.dart';
import '../../data/models/pantry_item.dart';
import '../../data/models/recipe.dart';
import '../../data/pantry_storage.dart';
import '../../data/recipe_storage.dart';
import '../../data/shopping_storage.dart';
import '../../domain/home_overview.dart';
import '../../domain/quantity.dart';
import '../../domain/shelf_life.dart';
import '../cooking/cook_suggestions_page.dart';
import '../recipes/recipe_detail_sheet.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.onOpenTab});

  /// Wechselt in einen anderen Bereich der Tab-Leiste.
  final ValueChanged<AppTab> onOpenTab;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final MealPlanStorage _plan = MealPlanStorage();
  final RecipeStorage _recipes = RecipeStorage();
  final PantryStorage _pantry = PantryStorage();
  final ShoppingStorage _shopping = ShoppingStorage();

  HomeOverview? _overview;
  Map<String, Recipe> _recipeById = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await _plan.initialize();
      await _recipes.initialize();
      await _pantry.initialize();
      await _shopping.initialize();
      if (!mounted) return;
      _reload();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  void _reload() {
    try {
      final now = DateTime.now();
      final today = ShelfLife.dateOnly(now);
      final recipes = _recipes.getRecipes();
      final overview = HomeOverview.build(
        now: now,
        plan: _plan.getEntries(today, today),
        recipes: recipes,
        pantry: _pantry.getItems(),
        shopping: _shopping.getItems(),
      );
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _recipeById = {for (final recipe in recipes) recipe.id: recipe};
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  Future<void> _openCookingSuggestions() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const CookSuggestionsPage()),
    );
    _reload();
  }

  Future<void> _openPlanned(MealPlanEntry entry) async {
    final recipe = _recipeById[entry.recipeId];
    if (recipe == null) {
      widget.onOpenTab(AppTab.plan);
      return;
    }
    await showRecipeDetail(
      context,
      recipe: recipe,
      storage: _recipes,
      servings: entry.servings,
      onCooked: () => _plan.setCooked(entry.id, true),
    );
    _reload();
  }

  Future<void> _openRecipe(Recipe recipe) async {
    await showRecipeDetail(context, recipe: recipe, storage: _recipes);
    _reload();
  }

  /// Kurzer Hinweis zum Ablaufdatum für die Startseite.
  String _expiryText(PantryItem item) {
    final info = ShelfLife.of(item, DateTime.now());
    final days = info.daysLeft ?? 0;
    return switch (info.level) {
      ExpiryLevel.useByExpired => 'Verbrauchsdatum überschritten',
      ExpiryLevel.bestBeforeExpired => 'MHD abgelaufen – bitte prüfen',
      ExpiryLevel.useBySoon || ExpiryLevel.bestBeforeSoon =>
        days == 0
            ? 'Läuft heute ab'
            : days == 1
            ? 'Läuft morgen ab'
            : 'Läuft in $days Tagen ab',
      ExpiryLevel.ok || ExpiryLevel.none => '',
    };
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleLarge),
  );

  Widget _hint(String text) => Card(
    child: ListTile(
      title: Text(
        text,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ),
  );

  List<Widget> _todaySection(HomeOverview overview) => [
    _sectionTitle('Heute geplant'),
    if (overview.today.isEmpty)
      Card(
        child: ListTile(
          leading: const Icon(Icons.calendar_today_outlined),
          title: const Text('Für heute ist nichts geplant'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => widget.onOpenTab(AppTab.plan),
        ),
      )
    else
      for (final entry in overview.today)
        Card(
          child: ListTile(
            leading: Icon(
              entry.cooked ? Icons.check_circle : Icons.restaurant_outlined,
            ),
            title: Text(_recipeById[entry.recipeId]?.title ?? entry.title),
            subtitle: Text(
              [
                entry.slot.label,
                if (entry.hasRecipe) '${entry.servings} Portionen',
                if (entry.cooked) 'gekocht',
              ].join(' · '),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openPlanned(entry),
          ),
        ),
  ];

  List<Widget> _expiringSection(HomeOverview overview) => [
    _sectionTitle('Läuft bald ab'),
    if (overview.expiring.isEmpty)
      _hint('Nichts läuft in den nächsten Tagen ab.')
    else
      Card(
        child: Column(
          children: [
            for (final item in overview.expiring)
              ListTile(
                title: Text(item.name),
                subtitle: Text(_expiryText(item)),
                trailing: Text(
                  Quantities.formatStored(item.quantity, item.unit),
                ),
              ),
            ListTile(
              title: const Text('Alle im Vorrat anzeigen'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => widget.onOpenTab(AppTab.pantry),
            ),
          ],
        ),
      ),
  ];

  List<Widget> _cookableSection(HomeOverview overview) {
    final shown = overview.cookable.take(HomeOverview.cookableLimit);
    return [
      _sectionTitle('Jetzt kochbar'),
      Card(
        child: Column(
          children: [
            if (overview.cookable.isEmpty)
              const ListTile(
                title: Text('Kein Rezept ist mit dem Vorrat kochbar.'),
              ),
            for (final match in shown)
              ListTile(
                leading: Icon(
                  match.missing == 0
                      ? Icons.check_circle_outline
                      : Icons.remove_circle_outline,
                ),
                title: Text(match.recipe.title),
                subtitle: Text(
                  match.missing == 0 ? 'Alles da' : 'Fehlt: 1 Zutat',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openRecipe(match.recipe),
              ),
            ListTile(
              title: const Text('Alle Kochvorschläge'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _openCookingSuggestions,
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _shoppingSection(HomeOverview overview) {
    final count = overview.openShoppingCount;
    return [
      _sectionTitle('Einkaufsliste'),
      Card(
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.shopping_cart_outlined),
              title: Text(
                count == 0
                    ? 'Nichts offen'
                    : count == 1
                    ? '1 Artikel offen'
                    : '$count Artikel offen',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => widget.onOpenTab(AppTab.shopping),
            ),
            for (final item in overview.firstShoppingItems)
              ListTile(
                dense: true,
                title: Text(item.name),
                trailing: Text(
                  Quantities.formatStored(item.quantity, item.unit),
                ),
              ),
          ],
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final overview = _overview;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
      children: [
        Text(
          'FoodLog',
          style: Theme.of(context).textTheme.headlineLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        const Text('Deine Küche. Dein Essen. Dein Plan.'),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Text('Daten konnten nicht geladen werden: $_error'),
          )
        else if (overview == null)
          const Padding(
            padding: EdgeInsets.only(top: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          ..._todaySection(overview),
          ..._expiringSection(overview),
          ..._cookableSection(overview),
          ..._shoppingSection(overview),
        ],
      ],
    );
  }
}
