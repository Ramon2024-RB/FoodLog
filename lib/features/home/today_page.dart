import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_tab.dart';
import '../../app/theme/foodlog_colors.dart';
import '../../data/models/meal_plan_entry.dart';
import '../../data/models/recipe.dart';
import '../../domain/german_dates.dart';
import '../../domain/home_overview.dart';
import '../../domain/shelf_life.dart';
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
import '../recipes/recipe_editor_sheet.dart';
import 'getting_started_card.dart';

/// Tab „Heute“: Erste Schritte, heutige Mahlzeiten, bald Ablaufendes,
/// Kochvorschläge und Einkaufsliste.
class TodayPage extends StatefulWidget {
  const TodayPage({super.key, required this.scrollController});

  final ScrollController scrollController;

  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> with DataPage {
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
    final now = DateTime.now();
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
        IconButton(
          tooltip: 'Wochenplan',
          onPressed: () => openMealPlanner(context),
          icon: const Icon(Icons.calendar_month_rounded),
        ),
      ],
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text(
              GermanDates.fullDay(DateTime.now()),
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

  List<Widget> _content(HomeOverview overview) {
    final settings = AppScope.of(context).settings;
    final showGettingStarted =
        !settings.gettingStartedHidden &&
        (!settings.gettingStartedCompleted || _showAllDone);
    return [
      if (showGettingStarted)
        GettingStartedCard(
          hasRecipe: _hasRecipes,
          hasPantry: _hasPantry,
          hasShopping: _hasShopping,
          onRecipe: () => showRecipeEditor(context, stores: stores),
          onPantry: () => showPantryEditor(context, stores: stores),
          onShopping: () => AppScope.of(context).openTab(AppTab.shopping),
          onHide: () {
            setState(() => _showAllDone = false);
            settings.hideGettingStarted();
          },
        ),
      ..._planned(overview),
      ..._expiring(overview),
      ..._cookable(overview),
      ..._shopping(overview),
    ];
  }

  List<Widget> _planned(HomeOverview overview) {
    final today = ShelfLife.dateOnly(DateTime.now());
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
            ),
          GroupRow(
            // Gleiche Breite wie die Tageszeit-Spalte der Planzeilen.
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

  Widget _slot(MealSlot slot, MealPlanEntry? entry, DateTime today) {
    Future<void> add() =>
        showRecipePicker(context, stores: stores, day: today, slot: slot);
    if (entry == null) {
      return PlanSlotRow(
        slot: slot,
        entry: null,
        emptyText: 'Noch nichts geplant',
        addLabel: '${slot.label} heute planen',
        onAdd: add,
      );
    }
    final recipe = entry.recipeId == null ? null : _recipes[entry.recipeId];
    final cover = recipe == null ? null : _covers[recipe.id];
    return PlanSlotRow(
      slot: slot,
      entry: entry,
      recipeAvailable: recipe != null,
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
    final today = ShelfLife.dateOnly(DateTime.now());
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

  List<Widget> _cookable(HomeOverview overview) {
    final matches = overview.cookable.take(HomeOverview.cookableLimit).toList();
    return [
      const GroupSectionTitle(title: 'Was kann ich heute kochen?'),
      if (matches.isEmpty)
        const GroupFooter('Mit deinem Vorrat passt gerade kein Rezept.')
      else ...[
        SuggestionGroup(
          matches: matches,
          covers: _covers,
          stores: stores,
          showShoppingButton: false,
          link: GroupLinkRow(
            label: 'Alle anzeigen',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const CookSuggestionsPage(),
              ),
            ),
          ),
        ),
      ],
    ];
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
                ? 'Die Einkaufsliste ist leer.'
                : count == 1
                ? '1 Artikel offen'
                : '$count Artikel offen',
            subtitle: count == 0
                ? null
                : '${names.join(', ')}${count > names.length ? ' …' : ''}',
            onTap: () => AppScope.of(context).openTab(AppTab.shopping),
          ),
        ],
      ),
    ];
  }
}
