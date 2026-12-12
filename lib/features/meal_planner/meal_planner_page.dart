import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/theme/foodlog_colors.dart';
import '../../data/models/meal_plan_entry.dart';
import '../../data/models/pantry_item.dart';
import '../../data/models/recipe.dart';
import '../../data/models/shopping_item.dart';
import '../../domain/german_dates.dart';
import '../../domain/plan_shopping.dart';
import '../../domain/shelf_life.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/feedback.dart';
import '../../widgets/nav_bar.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/surface_group.dart';
import '../../widgets/swipe_row.dart';
import '../common/data_page.dart';
import '../shopping/shopping_preview_sheet.dart';
import 'plan_actions.dart';
import 'plan_widgets.dart';

/// Essensplan als Unterseite: eine Woche mit Mittag und Abend je Tag,
/// Blättern per Pfeil oder Wischen, Zutaten der Woche für den Einkauf.
class MealPlannerPage extends StatefulWidget {
  const MealPlannerPage({super.key});

  @override
  State<MealPlannerPage> createState() => _MealPlannerPageState();
}

class _MealPlannerPageState extends State<MealPlannerPage> with DataPage {
  late DateTime _monday = GermanDates.weekStart(DateTime.now());
  List<MealPlanEntry> _entries = [];
  Map<String, Recipe> _recipes = {};
  Map<String, RecipePhoto> _covers = {};
  List<PantryItem> _pantry = [];
  List<ShoppingItem> _shopping = [];

  DateTime get _sunday =>
      DateTime(_monday.year, _monday.month, _monday.day + 6);

  @override
  void readData() {
    _entries = stores.plan.getEntries(_monday, _sunday);
    _recipes = {
      for (final recipe in stores.recipes.getRecipes()) recipe.id: recipe,
    };
    _covers = stores.recipes.coverPhotos();
    _pantry = stores.pantry.getItems();
    _shopping = stores.shopping.getItems();
    final settings = AppScope.of(context).settings;
    if (!settings.planHintSeen && stores.plan.hasAnyEntry()) {
      settings.markPlanHintSeen();
    }
  }

  void _showWeek(int offset) {
    setState(() {
      _monday = DateTime(_monday.year, _monday.month, _monday.day + 7 * offset);
    });
    refresh();
    SemanticsService.sendAnnouncement(
      View.of(context),
      GermanDates.weekLabel(_monday),
      Directionality.of(context),
    );
  }

  void _showCurrentWeek() {
    setState(() => _monday = GermanDates.weekStart(DateTime.now()));
    refresh();
  }

  bool get _isCurrentWeek => _monday == GermanDates.weekStart(DateTime.now());

  List<MealPlanEntry> get _openRecipeEntries => [
    for (final entry in _entries)
      if (!entry.cooked &&
          entry.recipeId != null &&
          _recipes.containsKey(entry.recipeId))
        entry,
  ];

  Future<void> _weekIngredients() async {
    final List<PlanShoppingLine> lines;
    try {
      lines = PlanShopping.collect(
        entries: _openRecipeEntries,
        recipes: _recipes,
        pantry: _pantry,
        shopping: _shopping,
        departmentFor: stores.shopping.suggestDepartment,
      );
    } on Object catch (error) {
      showFailure(
        context,
        'Die Zutaten konnten nicht zusammengestellt werden. Bitte versuche es '
        'noch einmal.',
        error: error,
      );
      return;
    }
    final count = await showShoppingPreview<PlanShoppingLine>(
      context,
      title: 'Zutaten der Woche',
      lines: [
        for (final line in lines)
          PreviewLine(
            name: line.name,
            quantityText: line.quantityText,
            department: line.department,
            subtitle: line.subtitle,
            selected: line.selected,
            value: line,
          ),
      ],
      onAdd: (selected) => stores.shopping.ensureAtLeast([
        for (final line in selected) line.toNeed(),
      ]),
    );
    if (count == null || !mounted) return;
    showMessage(
      context,
      count == 1 ? '1 Artikel hinzugefügt' : '$count Artikel hinzugefügt',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: ClampedAppBar(
        appBar: AppBar(
          title: const Text('Essensplan'),
          actions: [
            NavTextAction(
              label: 'Heute',
              onPressed: _isCurrentWeek ? null : _showCurrentWeek,
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
      body: Column(
        children: [
          _weekBar(),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _weekBar() {
    final theme = Theme.of(context);
    final colors = FoodLogColors.of(context);
    return Material(
      color: colors.background,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: navBarMaxTextScale,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Vorherige Woche',
                onPressed: () => _showWeek(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  GermanDates.weekLabel(_monday),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Nächste Woche',
                onPressed: () => _showWeek(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body() {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (loadFailed) {
      return LoadErrorState(
        text:
            'Der Essensplan konnte nicht geladen werden. Bitte versuche es '
            'noch einmal.',
        error: loadError,
        onRetry: retry,
      );
    }
    final settings = AppScope.of(context).settings;
    final today = ShelfLife.dateOnly(DateTime.now());
    final bottom = MediaQuery.paddingOf(context).bottom;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity.abs() < 300) return;
        _showWeek(velocity < 0 ? 1 : -1);
      },
      child: ListView(
        padding: EdgeInsets.only(bottom: bottom + 24),
        children: [
          for (final day in GermanDates.weekDays(_monday)) ..._day(day, today),
          if (_entries.isEmpty && !settings.planHintSeen)
            const GroupFooter('Tippe auf +, um ein Gericht zu planen.'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: _openRecipeEntries.isEmpty ? null : _weekIngredients,
              icon: const Icon(Icons.add_shopping_cart_rounded),
              label: const Text('Zutaten der Woche auf die Einkaufsliste'),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _day(DateTime day, DateTime today) {
    final colors = FoodLogColors.of(context);
    final isToday = day == today;
    return [
      GroupSectionTitle(
        title: GermanDates.longDay(day),
        color: isToday ? colors.primary : null,
        trailing: isToday ? const TodayBadge() : null,
      ),
      SurfaceGroup(
        dividerIndent: 72,
        children: [for (final slot in MealSlot.values) _slot(day, slot)],
      ),
    ];
  }

  Widget _slot(DateTime day, MealSlot slot) {
    final entry = _entries
        .where((item) => item.date == day && item.slot == slot)
        .firstOrNull;
    final weekday = GermanDates.longDay(day).split(',').first;
    void add() => planSlot(context, stores, day, slot);
    if (entry == null) {
      return PlanSlotRow(
        slot: slot,
        entry: null,
        addLabel: '${slot.label} am $weekday planen',
        onAdd: add,
      );
    }
    final recipe = entry.recipeId == null ? null : _recipes[entry.recipeId];
    final cover = recipe == null ? null : _covers[recipe.id];
    void delete() {
      deletePlanEntry(context, stores, entry);
      refresh();
    }

    return SwipeRow(
      key: ValueKey('plan-${entry.id}'),
      onDelete: delete,
      child: PlanSlotRow(
        slot: slot,
        entry: entry,
        recipeAvailable: recipe != null,
        yieldUnit: recipe?.yieldUnit ?? YieldUnit.portions,
        photo: cover == null ? null : stores.recipes.photoFile(cover),
        addLabel: '${slot.label} am $weekday planen',
        onAdd: add,
        onTap: () => recipe == null
            ? showPlanEntryActions(context, stores, entry)
            : openPlanEntry(context, stores, entry),
        onLongPress: () => showPlanEntryActions(context, stores, entry),
        actions: {
          const CustomSemanticsAction(label: 'Aktionen'): () =>
              showPlanEntryActions(context, stores, entry),
          const CustomSemanticsAction(label: 'Löschen'): delete,
        },
      ),
    );
  }
}

/// Öffnet den Essensplan als Unterseite.
Future<void> openMealPlanner(BuildContext context) {
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const MealPlannerPage()));
}
