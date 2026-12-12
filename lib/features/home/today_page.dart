import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_tab.dart';
import '../../app/theme/foodlog_colors.dart';
import '../../data/models/meal_plan_entry.dart';
import '../../data/models/recipe.dart';
import '../../domain/german_dates.dart';
import '../../domain/greeting.dart';
import '../../domain/hero_meal.dart';
import '../../domain/home_overview.dart';
import '../../domain/shelf_life.dart';
import '../../widgets/buttons.dart';
import '../../widgets/empty_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/large_title_scaffold.dart';
import '../../widgets/surface_group.dart';
import '../common/data_page.dart';
import '../cooking/cook_suggestions_page.dart';
import '../meal_planner/meal_planner_page.dart';
import '../meal_planner/plan_actions.dart';
import '../meal_planner/plan_sheets.dart';
import '../meal_planner/plan_widgets.dart';
import '../pantry/pantry_actions.dart';
import '../pantry/pantry_editor_sheet.dart';
import '../pantry/pantry_row.dart';
import '../recipes/import/recipe_import.dart';
import 'today_hero_card.dart';
import 'welcome_card.dart';

/// Tab „Heute“: Kopfkarte (Willkommen oder „Was kochen wir heute?“),
/// heutige Mahlzeiten, bald Ablaufendes, Kochvorschläge und Einkaufsliste.
class TodayPage extends StatefulWidget {
  const TodayPage({super.key, required this.scrollController});

  final ScrollController scrollController;

  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> with DataPage {
  /// Zeitpunkt des letzten Ladens; Datum, Gruß und Zielmahlzeit werden beim
  /// Laden und bei jeder Rückkehr in die App neu berechnet.
  DateTime _now = DateTime.now();
  HomeOverview? _overview;
  Map<String, Recipe> _recipes = {};
  Map<String, RecipePhoto> _covers = {};
  int _weekPlanned = 0;
  bool _hasRecipes = false;
  bool _hasPantry = false;
  bool _hasShopping = false;

  /// Zeigt in dieser Sitzung einmal „Alles bereit“, nachdem alle Schritte
  /// erledigt sind.
  bool _showAllDone = false;

  @override
  void readData() {
    final now = _now = DateTime.now();
    final today = ShelfLife.dateOnly(now);
    final recipes = stores.recipes.getRecipes();
    final pantry = stores.pantry.getItems();
    final shopping = stores.shopping.getItems();
    final monday = GermanDates.weekStart(today);
    final sunday = DateTime(monday.year, monday.month, monday.day + 6);
    _overview = HomeOverview.build(
      now: now,
      plan: stores.plan.getEntries(today, today),
      recipes: recipes,
      pantry: pantry,
      shopping: shopping,
    );
    _recipes = {for (final recipe in recipes) recipe.id: recipe};
    _covers = stores.recipes.coverPhotos();
    _weekPlanned = stores.plan.getEntries(monday, sunday).length;
    _hasRecipes = recipes.isNotEmpty;
    _hasPantry = pantry.isNotEmpty;
    _hasShopping = shopping.isNotEmpty;

    final settings = AppScope.of(context).settings;
    if (_hasRecipes &&
        _hasPantry &&
        _hasShopping &&
        !settings.gettingStartedCompleted &&
        !settings.gettingStartedHidden) {
      _showAllDone = true;
      settings.markGettingStartedCompleted();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);
    return LargeTitleScaffold(
      title: 'Heute',
      controller: widget.scrollController,
      actions: [
        CircleStepButton(
          icon: Icons.calendar_month_rounded,
          label: 'Wochenplan',
          onPressed: () => openMealPlanner(context),
        ),
      ],
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text(
              GermanDates.fullDay(_now),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.inkSecondary,
              ),
            ),
          ),
        ),
        if (loading)
          const SliverFillRemaining(
            child: Center(child: CircularProgressIndicator()),
          )
        else if (loadFailed)
          SliverFillRemaining(
            child: LoadErrorState(
              text:
                  'Die Übersicht konnte nicht geladen werden. Bitte versuche '
                  'es noch einmal.',
              error: loadError,
              onRetry: retry,
            ),
          )
        else
          SliverList.list(children: _content(_overview!)),
      ],
    );
  }

  /// Willkommenskarte genau unter der bisherigen Bedingung für „Erste
  /// Schritte“, sonst Hero-Karte.
  bool get _showWelcome {
    final settings = AppScope.of(context).settings;
    return !settings.gettingStartedHidden &&
        (!settings.gettingStartedCompleted || _showAllDone);
  }

  List<Widget> _content(HomeOverview overview) {
    final showWelcome = _showWelcome;
    final hero = HeroMeal.select(_now, overview.today);
    return [
      AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 250),
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          children: [...previous, ?current],
        ),
        child: showWelcome ? _welcomeCard() : _heroCard(hero),
      ),
      ..._planned(overview, showWelcome ? null : hero.slot),
      ..._expiring(overview),
      ..._cookable(overview, showWelcome),
      ..._shopping(overview),
    ];
  }

  Widget _welcomeCard() {
    final settings = AppScope.of(context).settings;
    return WelcomeCard(
      key: const ValueKey('welcome'),
      greeting: Greeting.forTime(_now),
      hasRecipe: _hasRecipes,
      hasPantry: _hasPantry,
      hasShopping: _hasShopping,
      onRecipe: () => showAddRecipeOptions(context, stores: stores),
      onPantry: () => showPantryEditor(context, stores: stores),
      onShopping: () => AppScope.of(context).openTab(AppTab.shopping),
      onHide: () {
        setState(() => _showAllDone = false);
        settings.hideGettingStarted();
      },
    );
  }

  Widget _heroCard(HeroMeal hero) {
    final entry = hero.entry;
    final recipe = entry?.recipeId == null ? null : _recipes[entry!.recipeId];
    final cover = recipe == null ? null : _covers[recipe.id];
    final today = ShelfLife.dateOnly(_now);
    return TodayHeroCard(
      key: const ValueKey('hero'),
      greeting: Greeting.forTime(_now),
      meal: hero,
      hasRecipes: _hasRecipes,
      recipeAvailable: recipe != null,
      yieldUnit: recipe?.yieldUnit ?? YieldUnit.portions,
      photo: cover == null ? null : stores.recipes.photoFile(cover),
      onPlan: () => showRecipePicker(
        context,
        stores: stores,
        day: today,
        slot: hero.slot,
      ),
      onCreateRecipe: () => showAddRecipeOptions(context, stores: stores),
      onCook: entry == null
          ? null
          : () => cookPlanEntry(context, stores, entry),
      onCooked: entry == null
          ? null
          : () => markPlanEntryCooked(context, stores, entry),
      onOpen: entry == null
          ? null
          : () => openPlanEntry(context, stores, entry),
      onActions: entry == null
          ? null
          : () => showPlanEntryActions(context, stores, entry),
      onPlanAhead: () => openMealPlanner(context),
    );
  }

  /// [heroSlot] ist die Zielmahlzeit der sichtbaren Hero-Karte; ihre Zeile
  /// zeigt keine eigenen Buttons.
  List<Widget> _planned(HomeOverview overview, MealSlot? heroSlot) {
    final today = ShelfLife.dateOnly(_now);
    return [
      const GroupSectionTitle(title: 'Heute geplant'),
      SurfaceGroup(
        dividerIndent: 72,
        children: [
          for (final slot in MealSlot.values)
            _slot(
              slot,
              overview.today.where((entry) => entry.slot == slot).firstOrNull,
              today,
              showActions: slot != heroSlot,
            ),
          GroupRow(
            // Gleiche Breite wie die Kacheln der Planzeilen.
            leading: const SizedBox(
              width: 44,
              child: Center(
                child: IconTile(icon: Icons.calendar_month_rounded),
              ),
            ),
            title: 'Wochenplan',
            subtitle: '$_weekPlanned von 14 Mahlzeiten geplant',
            onTap: () => openMealPlanner(context),
          ),
        ],
      ),
    ];
  }

  Widget _slot(
    MealSlot slot,
    MealPlanEntry? entry,
    DateTime today, {
    required bool showActions,
  }) {
    Future<void> add() =>
        showRecipePicker(context, stores: stores, day: today, slot: slot);
    if (entry == null) {
      return PlanSlotRow(
        slot: slot,
        entry: null,
        tiles: true,
        emptyText: 'Noch frei',
        addLabel: '${slot.label} heute planen',
        onAdd: add,
      );
    }
    final recipe = entry.recipeId == null ? null : _recipes[entry.recipeId];
    final cover = recipe == null ? null : _covers[recipe.id];
    return PlanSlotRow(
      slot: slot,
      entry: entry,
      tiles: true,
      showActions: showActions,
      recipeAvailable: recipe != null,
      yieldUnit: recipe?.yieldUnit ?? YieldUnit.portions,
      photo: cover == null ? null : stores.recipes.photoFile(cover),
      addLabel: '${slot.label} heute planen',
      onAdd: add,
      onTap: () => recipe == null
          ? showPlanEntryActions(context, stores, entry)
          : openPlanEntry(context, stores, entry),
      onLongPress: () => showPlanEntryActions(context, stores, entry),
      actions: {
        const CustomSemanticsAction(label: 'Aktionen'): () =>
            showPlanEntryActions(context, stores, entry),
      },
      onCook: recipe == null
          ? null
          : () => cookPlanEntry(context, stores, entry),
      onCooked: () => markPlanEntryCooked(context, stores, entry),
    );
  }

  List<Widget> _expiring(HomeOverview overview) {
    if (overview.expiring.isEmpty) return const [];
    final today = ShelfLife.dateOnly(_now);
    return [
      const GroupSectionTitle(title: 'Läuft bald ab'),
      SurfaceGroup(
        dividerIndent: 16,
        children: [
          for (final item in overview.expiring)
            PantryRow(
              item: item,
              today: today,
              onTap: () =>
                  showPantryEditor(context, stores: stores, item: item),
              onLongPress: () => showPantryActions(context, stores, item),
              actions: {
                const CustomSemanticsAction(label: 'Aufgebraucht'): () =>
                    useUpPantryItem(context, stores, item),
              },
            ),
          GroupLinkRow(
            label: 'Alle im Vorrat anzeigen',
            onTap: () => AppScope.of(context).openTab(AppTab.pantry),
          ),
        ],
      ),
    ];
  }

  List<Widget> _cookable(HomeOverview overview, bool showWelcome) {
    final matches = overview.cookable.take(HomeOverview.cookableLimit).toList();
    void openSuggestions() => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const CookSuggestionsPage()),
    );
    final Widget body;
    if (matches.isNotEmpty) {
      body = SuggestionGroup(
        matches: matches,
        covers: _covers,
        stores: stores,
        showShoppingButton: false,
        link: GroupLinkRow(label: 'Alle anzeigen', onTap: openSuggestions),
      );
    } else if (!_hasRecipes) {
      // „Rezept anlegen“ bietet bereits die Kopfkarte an.
      body = const EmptyCard(
        icon: Icons.eco_rounded,
        tone: IconTileTone.herb,
        text:
            'Leg deine Lieblingsrezepte an – dann zeigt dir FoodLog hier, '
            'was du mit deinem Vorrat kochen kannst.',
      );
    } else if (!_hasPantry) {
      body = EmptyCard(
        icon: Icons.eco_rounded,
        tone: IconTileTone.herb,
        text:
            'Erfasse deinen Vorrat, dann siehst du hier, was du kochen kannst.',
        // Die Willkommenskarte führt schon zum Vorrat.
        link: showWelcome
            ? null
            : GroupLinkRow(
                label: 'Zum Vorrat',
                onTap: () => AppScope.of(context).openTab(AppTab.pantry),
              ),
      );
    } else {
      body = EmptyCard(
        icon: Icons.eco_rounded,
        tone: IconTileTone.herb,
        text: 'Mit deinem Vorrat passt gerade kein Rezept.',
        link: GroupLinkRow(label: 'Was fehlt?', onTap: openSuggestions),
      );
    }
    return [const GroupSectionTitle(title: 'Was kann ich heute kochen?'), body];
  }

  List<Widget> _shopping(HomeOverview overview) {
    final count = overview.openShoppingCount;
    final names = overview.firstShoppingItems.map((item) => item.name);
    return [
      const GroupSectionTitle(title: 'Einkaufsliste'),
      SurfaceGroup(
        children: [
          GroupRow(
            icon: Icons.shopping_cart_rounded,
            title: count == 0
                ? 'Nichts zu besorgen'
                : count == 1
                ? '1 Artikel offen'
                : '$count Artikel offen',
            subtitle: count == 0
                ? 'Tippe, um etwas aufzuschreiben.'
                : '${names.join(', ')}${count > names.length ? ' …' : ''}',
            onTap: () => AppScope.of(context).openTab(AppTab.shopping),
          ),
        ],
      ),
    ];
  }
}
