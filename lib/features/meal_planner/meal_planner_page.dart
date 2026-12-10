import 'package:material_ui/material_ui.dart';

import '../../data/meal_plan_storage.dart';
import '../../data/models/meal_plan_entry.dart';
import '../../data/models/recipe.dart';
import '../../data/pantry_storage.dart';
import '../../data/recipe_storage.dart';
import '../../data/shopping_storage.dart';
import '../../domain/departments.dart';
import '../../domain/german_dates.dart';
import '../../domain/plan_shopping.dart';
import '../../domain/shelf_life.dart';
import '../cooking/cooked_flow.dart';
import '../recipes/recipe_detail_sheet.dart';

/// Essensplan: Woche Mo–So mit Mittag und Abend.
class MealPlannerPage extends StatefulWidget {
  const MealPlannerPage({super.key});

  @override
  State<MealPlannerPage> createState() => _MealPlannerPageState();
}

class _MealPlannerPageState extends State<MealPlannerPage> {
  final MealPlanStorage _plan = MealPlanStorage();
  final RecipeStorage _recipes = RecipeStorage();
  final PantryStorage _pantry = PantryStorage();
  final ShoppingStorage _shopping = ShoppingStorage();

  DateTime _weekStart = GermanDates.weekStart(DateTime.now());
  List<MealPlanEntry> _entries = [];
  Map<String, Recipe> _recipeById = {};
  bool _everPlanned = true;
  bool _loading = true;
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
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  DateTime get _weekEnd =>
      DateTime(_weekStart.year, _weekStart.month, _weekStart.day + 6);

  bool get _isCurrentWeek =>
      _weekStart == GermanDates.weekStart(DateTime.now());

  void _reload() {
    try {
      final entries = _plan.getEntries(_weekStart, _weekEnd);
      final recipes = {for (final r in _recipes.getRecipes()) r.id: r};
      final everPlanned = _plan.hasAnyEntry();
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _recipeById = recipes;
        _everPlanned = everPlanned;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  void _showMessage(String text, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text), action: action));
  }

  void _run(void Function() action) {
    try {
      action();
      _reload();
    } catch (e) {
      _showMessage('Aktion fehlgeschlagen: $e');
    }
  }

  void _changeWeek(int weeks) {
    setState(() {
      _weekStart = DateTime(
        _weekStart.year,
        _weekStart.month,
        _weekStart.day + 7 * weeks,
      );
    });
    _reload();
  }

  void _goToToday() {
    setState(() => _weekStart = GermanDates.weekStart(DateTime.now()));
    _reload();
  }

  MealPlanEntry? _entryAt(DateTime day, MealSlot slot) => _entries
      .where((entry) => entry.date == day && entry.slot == slot)
      .firstOrNull;

  /// Titel eines Eintrags: aktueller Rezepttitel, sonst gespeicherter Titel.
  String _titleOf(MealPlanEntry entry) =>
      _recipeById[entry.recipeId]?.title ?? entry.title;

  // ---------------------------------------------------------------- Planen

  Future<void> _planSlot(DateTime day, MealSlot slot) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: const Text('Rezept wählen'),
              onTap: () => Navigator.pop(sheetContext, 'recipe'),
            ),
            ListTile(
              leading: const Icon(Icons.edit_note),
              title: const Text('Freitext eingeben'),
              onTap: () => Navigator.pop(sheetContext, 'text'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'recipe') await _chooseRecipe(day, slot);
    if (choice == 'text') await _enterText(day, slot);
  }

  Future<void> _chooseRecipe(DateTime day, MealSlot slot) async {
    final recipes = _recipeById.values.toList()
      ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    if (recipes.isEmpty) {
      _showMessage('Lege zuerst ein Rezept an.');
      return;
    }
    final result = await showModalBottomSheet<(Recipe, int)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _RecipePickerSheet(recipes: recipes),
    );
    if (result == null || !mounted) return;
    _run(() => _plan.assignRecipe(day, slot, result.$1, result.$2));
  }

  Future<void> _enterText(DateTime day, MealSlot slot) async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) => const _FreeTextDialog(),
    );
    if (text == null || text.trim().isEmpty || !mounted) return;
    _run(() => _plan.assignText(day, slot, text));
  }

  // -------------------------------------------------------------- Aktionen

  Future<void> _openEntry(MealPlanEntry entry) async {
    final recipe = _recipeById[entry.recipeId];
    if (recipe == null) {
      await _showActions(entry);
      return;
    }
    await showRecipeDetail(
      context,
      recipe: recipe,
      storage: _recipes,
      servings: entry.servings,
      onCooked: () => _run(() => _plan.setCooked(entry.id, true)),
    );
  }

  Future<void> _markCooked(MealPlanEntry entry) async {
    final recipe = _recipeById[entry.recipeId];
    if (recipe == null) {
      _run(() => _plan.setCooked(entry.id, true));
      return;
    }
    final confirmed = await showCookedFlow(
      context,
      recipe: recipe,
      servings: entry.servings,
    );
    if (confirmed) _run(() => _plan.setCooked(entry.id, true));
  }

  Future<void> _changeServings(MealPlanEntry entry) async {
    final recipe = _recipeById[entry.recipeId];
    final servings = await showDialog<int>(
      context: context,
      builder: (_) => _ServingsDialog(
        initial: entry.servings,
        unit: recipe?.yieldUnit ?? YieldUnit.portions,
      ),
    );
    if (servings == null || !mounted) return;
    _run(() => _plan.setServings(entry.id, servings));
  }

  Future<void> _move(MealPlanEntry entry) async {
    final target = await showModalBottomSheet<(DateTime, MealSlot)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _MoveSheet(weekStart: _weekStart, current: entry),
    );
    if (target == null || !mounted) return;
    final (day, slot) = target;
    var conflict = MoveConflict.replace;
    if (_plan.isOccupied(entry, day, slot)) {
      final choice = await showDialog<MoveConflict>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Platz ist schon belegt'),
          content: Text(
            '${GermanDates.longDay(day)}, ${slot.label} ist schon geplant.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Abbrechen'),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, MoveConflict.replace),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(dialogContext).colorScheme.error,
              ),
              child: const Text('Ersetzen'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, MoveConflict.swap),
              child: const Text('Tauschen'),
            ),
          ],
        ),
      );
      if (choice == null || !mounted) return;
      conflict = choice;
    }
    _run(() => _plan.move(entry, day, slot, conflict: conflict));
  }

  void _delete(MealPlanEntry entry) {
    _run(() => _plan.delete(entry.id));
    _showMessage(
      '${_titleOf(entry)} entfernt',
      action: SnackBarAction(
        label: 'Rückgängig',
        onPressed: () => _run(() => _plan.restore(entry)),
      ),
    );
  }

  Future<void> _showActions(MealPlanEntry entry) async {
    final hasRecipe = _recipeById.containsKey(entry.recipeId);
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasRecipe)
              ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: const Text('Rezept öffnen'),
                onTap: () => Navigator.pop(sheetContext, 'open'),
              ),
            if (entry.cooked)
              ListTile(
                leading: const Icon(Icons.undo),
                title: const Text('Nicht gekocht'),
                onTap: () => Navigator.pop(sheetContext, 'uncook'),
              )
            else
              ListTile(
                leading: const Icon(Icons.check_circle_outline),
                title: const Text('Gekocht'),
                onTap: () => Navigator.pop(sheetContext, 'cooked'),
              ),
            if (hasRecipe)
              ListTile(
                leading: const Icon(Icons.people_outline),
                title: const Text('Portionen ändern'),
                onTap: () => Navigator.pop(sheetContext, 'servings'),
              ),
            ListTile(
              leading: const Icon(Icons.swap_vert),
              title: const Text('Verschieben …'),
              onTap: () => Navigator.pop(sheetContext, 'move'),
            ),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: Theme.of(sheetContext).colorScheme.error,
              ),
              title: Text(
                'Löschen',
                style: TextStyle(
                  color: Theme.of(sheetContext).colorScheme.error,
                ),
              ),
              onTap: () => Navigator.pop(sheetContext, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'open':
        await _openEntry(entry);
      case 'cooked':
        await _markCooked(entry);
      case 'uncook':
        _run(() => _plan.setCooked(entry.id, false));
      case 'servings':
        await _changeServings(entry);
      case 'move':
        await _move(entry);
      case 'delete':
        _delete(entry);
    }
  }

  // ------------------------------------------------------ Zutaten der Woche

  bool get _hasRecipesThisWeek => _entries.any(
    (entry) => !entry.cooked && _recipeById.containsKey(entry.recipeId),
  );

  Future<void> _weekIngredients() async {
    final lines = await showModalBottomSheet<List<PlanShoppingLine>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _WeekIngredientsSheet(
        build: (fromToday, subtractPantry) {
          final today = ShelfLife.dateOnly(DateTime.now());
          final from = fromToday && today.isAfter(_weekStart)
              ? today
              : _weekStart;
          return PlanShopping.collect(
            entries: _plan.getEntries(from, _weekEnd),
            recipes: _recipeById,
            pantry: _pantry.getItems(),
            shopping: _shopping.getItems(),
            departmentFor: _shopping.suggestDepartment,
            subtractPantry: subtractPantry,
          );
        },
        canStartToday: _isCurrentWeek,
      ),
    );
    if (lines == null || lines.isEmpty || !mounted) return;
    try {
      _shopping.addAll(lines.map((line) => line.toNeed()));
      _showMessage('${lines.length} Artikel hinzugefügt');
    } catch (e) {
      _showMessage('Einkaufsliste nicht geändert: $e');
    }
  }

  // ------------------------------------------------------------- Anzeige

  Widget _slotTile(DateTime day, MealSlot slot) {
    final theme = Theme.of(context);
    final entry = _entryAt(day, slot);
    final dayName = GermanDates.weekdays[day.weekday - 1];
    if (entry == null) {
      return Semantics(
        label: '$dayName, ${slot.label}, nicht geplant',
        child: ListTile(
          title: Text(
            slot.label,
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          ),
          trailing: IconButton(
            tooltip: '${slot.label} am $dayName planen',
            icon: Icon(Icons.add, color: theme.colorScheme.primary),
            onPressed: () => _planSlot(day, slot),
          ),
          onTap: () => _planSlot(day, slot),
        ),
      );
    }
    final recipe = _recipeById[entry.recipeId];
    final cover = recipe == null
        ? null
        : _recipes.getPhotos(recipe.id).where((p) => p.isCover).firstOrNull;
    final title = _titleOf(entry);
    final Widget leading;
    if (entry.cooked) {
      leading = Icon(Icons.check_circle, color: theme.colorScheme.primary);
    } else if (cover != null) {
      leading = ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.file(
          _recipes.photoFile(cover),
          width: 44,
          height: 44,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          errorBuilder: (_, error, stackTrace) =>
              const Icon(Icons.restaurant_menu),
        ),
      );
    } else {
      leading = Icon(
        recipe == null ? Icons.edit_note : Icons.restaurant_menu,
        color: theme.colorScheme.onSurfaceVariant,
      );
    }
    final servingsText = recipe == null ? null : '${entry.servings} Port.';
    return Dismissible(
      key: ValueKey(entry.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: theme.colorScheme.error,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Icon(Icons.delete_outline, color: theme.colorScheme.onError),
      ),
      onDismissed: (_) => _delete(entry),
      child: Semantics(
        label:
            '$dayName, ${slot.label}, $title'
            '${servingsText == null ? '' : ', ${entry.servings} Portionen'}'
            '${entry.cooked ? ', gekocht' : ''}',
        excludeSemantics: true,
        child: ListTile(
          leading: SizedBox(
            width: 44,
            height: 44,
            child: Center(child: leading),
          ),
          title: Text(
            title,
            style: TextStyle(
              fontStyle: entry.hasRecipe ? null : FontStyle.italic,
              color: entry.cooked ? theme.colorScheme.onSurfaceVariant : null,
            ),
          ),
          subtitle: Text(entry.cooked ? '${slot.label} · Gekocht' : slot.label),
          trailing: servingsText == null ? null : Text(servingsText),
          onTap: () => _openEntry(entry),
          onLongPress: () => _showActions(entry),
        ),
      ),
    );
  }

  Widget _day(DateTime day) {
    final theme = Theme.of(context);
    final isToday = day == ShelfLife.dateOnly(DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 6),
          child: Row(
            children: [
              Text(
                GermanDates.longDay(day),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: isToday ? theme.colorScheme.primary : null,
                ),
              ),
              if (isToday) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Heute',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _slotTile(day, MealSlot.lunch),
              const Divider(height: 1),
              _slotTile(day, MealSlot.dinner),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Der Essensplan konnte nicht geladen werden.'),
              const SizedBox(height: 10),
              SelectableText(_error!),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _initialize,
                child: const Text('Erneut versuchen'),
              ),
            ],
          ),
        ),
      );
    }
    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Essensplan',
                  style: theme.textTheme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton(
                onPressed: _isCurrentWeek ? null : _goToToday,
                child: const Text('Heute'),
              ),
            ],
          ),
        ),
        Row(
          children: [
            IconButton(
              tooltip: 'Vorherige Woche',
              onPressed: () => _changeWeek(-1),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                GermanDates.weekLabel(_weekStart),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: 'Nächste Woche',
              onPressed: () => _changeWeek(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Expanded(
          child: GestureDetector(
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (velocity.abs() < 300) return;
              _changeWeek(velocity < 0 ? 1 : -1);
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
              children: [
                if (!_everPlanned)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Tippe auf +, um ein Gericht zu planen.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                for (final day in GermanDates.weekDays(_weekStart)) _day(day),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _hasRecipesThisWeek ? _weekIngredients : null,
                  icon: const Icon(Icons.add_shopping_cart),
                  label: const Text('Zutaten der Woche auf die Einkaufsliste'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Rezept suchen und Portionen wählen.
class _RecipePickerSheet extends StatefulWidget {
  const _RecipePickerSheet({required this.recipes});

  final List<Recipe> recipes;

  @override
  State<_RecipePickerSheet> createState() => _RecipePickerSheetState();
}

class _RecipePickerSheetState extends State<_RecipePickerSheet> {
  String _query = '';
  Recipe? _selected;
  int _servings = 1;

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final visible = widget.recipes
        .where(
          (recipe) =>
              query.isEmpty ||
              recipe.title.toLowerCase().contains(query) ||
              recipe.ingredientLines.any(
                (line) => line.toLowerCase().contains(query),
              ),
        )
        .toList();
    final selected = _selected;
    return FractionallySizedBox(
      heightFactor: 0.9,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Rezept wählen',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: selected == null
                      ? null
                      : () => Navigator.pop(context, (selected, _servings)),
                  child: const Text('Speichern'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              autofocus: true,
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                hintText: 'Suchen',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          if (selected != null)
            ListTile(
              title: const Text('Portionen'),
              subtitle: Text(selected.yieldUnit.format(_servings)),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Verringern',
                    onPressed: _servings > 1
                        ? () => setState(() => _servings--)
                        : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  IconButton(
                    tooltip: 'Erhöhen',
                    onPressed: _servings < 999
                        ? () => setState(() => _servings++)
                        : null,
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
            ),
          Expanded(
            child: visible.isEmpty
                ? Center(child: Text('Keine Treffer für „$_query“'))
                : RadioGroup<String>(
                    groupValue: selected?.id,
                    onChanged: (id) => setState(() {
                      final recipe = visible.firstWhere((r) => r.id == id);
                      _selected = recipe;
                      _servings = recipe.yieldCount;
                    }),
                    child: ListView(
                      children: [
                        for (final recipe in visible)
                          RadioListTile<String>(
                            value: recipe.id,
                            title: Text(recipe.title),
                            subtitle: Text(
                              '${recipe.minutes} Min. · ${recipe.yieldText}',
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _FreeTextDialog extends StatefulWidget {
  const _FreeTextDialog();

  @override
  State<_FreeTextDialog> createState() => _FreeTextDialogState();
}

class _FreeTextDialogState extends State<_FreeTextDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Freitext'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'z. B. Reste'),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final suggestion in const ['Reste', 'Auswärts', 'Bestellt'])
                ActionChip(
                  label: Text(suggestion),
                  onPressed: () =>
                      setState(() => _controller.text = suggestion),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: _controller.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('Speichern'),
        ),
      ],
    );
  }
}

class _ServingsDialog extends StatefulWidget {
  const _ServingsDialog({required this.initial, required this.unit});

  final int initial;
  final YieldUnit unit;

  @override
  State<_ServingsDialog> createState() => _ServingsDialogState();
}

class _ServingsDialogState extends State<_ServingsDialog> {
  late int _value = widget.initial;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Portionen ändern'),
      content: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: 'Verringern',
            onPressed: _value > 1 ? () => setState(() => _value--) : null,
            icon: const Icon(Icons.remove_circle_outline),
          ),
          Text(
            widget.unit.format(_value),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          IconButton(
            tooltip: 'Erhöhen',
            onPressed: _value < 999 ? () => setState(() => _value++) : null,
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _value),
          child: const Text('Speichern'),
        ),
      ],
    );
  }
}

/// Ziel wählen: Tage der sichtbaren und der folgenden Woche, je Tag Mittag
/// oder Abend.
class _MoveSheet extends StatelessWidget {
  const _MoveSheet({required this.weekStart, required this.current});

  final DateTime weekStart;
  final MealPlanEntry current;

  @override
  Widget build(BuildContext context) {
    final days = [
      ...GermanDates.weekDays(weekStart),
      ...GermanDates.weekDays(
        DateTime(weekStart.year, weekStart.month, weekStart.day + 7),
      ),
    ];
    return FractionallySizedBox(
      heightFactor: 0.85,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'Verschieben',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final day in days)
                  ListTile(
                    title: Text(GermanDates.longDay(day)),
                    trailing: Wrap(
                      spacing: 8,
                      children: [
                        for (final slot in MealSlot.values)
                          ChoiceChip(
                            label: Text(slot.label),
                            selected:
                                day == current.date && slot == current.slot,
                            onSelected: (_) =>
                                Navigator.pop(context, (day, slot)),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Vorschau „Zutaten der Woche“ mit Haken pro Zeile.
class _WeekIngredientsSheet extends StatefulWidget {
  const _WeekIngredientsSheet({
    required this.build,
    required this.canStartToday,
  });

  /// Berechnet die Zeilen für Zeitraum („ab heute“) und Vorratsabzug.
  final List<PlanShoppingLine> Function(bool fromToday, bool subtractPantry)
  build;

  /// „Ab heute“ ist nur in der aktuellen Woche sinnvoll.
  final bool canStartToday;

  @override
  State<_WeekIngredientsSheet> createState() => _WeekIngredientsSheetState();
}

class _WeekIngredientsSheetState extends State<_WeekIngredientsSheet> {
  bool _fromToday = false;
  bool _subtractPantry = true;
  late List<PlanShoppingLine> _lines = widget.build(false, true);

  void _rebuild() =>
      setState(() => _lines = widget.build(_fromToday, _subtractPantry));

  @override
  Widget build(BuildContext context) {
    final selected = _lines.where((line) => line.selected).toList();
    final theme = Theme.of(context);
    return FractionallySizedBox(
      heightFactor: 0.92,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Zutaten der Woche',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: selected.isEmpty
                      ? null
                      : () => Navigator.pop(context, selected),
                  child: Text('Hinzufügen (${selected.length})'),
                ),
              ],
            ),
          ),
          if (widget.canStartToday)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Ganze Woche')),
                  ButtonSegment(value: true, label: Text('Ab heute')),
                ],
                selected: {_fromToday},
                onSelectionChanged: (value) {
                  _fromToday = value.first;
                  _rebuild();
                },
              ),
            ),
          SwitchListTile(
            value: _subtractPantry,
            onChanged: (value) {
              _subtractPantry = value;
              _rebuild();
            },
            title: const Text('Vorrat abziehen'),
          ),
          const Divider(height: 1),
          Expanded(
            child: _lines.isEmpty
                ? const Center(child: Text('Keine Zutaten in diesem Zeitraum.'))
                : ListView(
                    children: [
                      for (final department in Department.values)
                        if (_lines.any((l) => l.department == department)) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                            child: Text(
                              department.label,
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          for (final line in _lines.where(
                            (l) => l.department == department,
                          ))
                            CheckboxListTile(
                              value: line.selected,
                              onChanged: (value) => setState(
                                () => line.selected = value ?? false,
                              ),
                              title: Text(
                                line.quantityText.isEmpty
                                    ? line.name
                                    : '${line.name}  ${line.quantityText}',
                              ),
                              subtitle: line.subtitle == null
                                  ? null
                                  : Text(line.subtitle!),
                            ),
                        ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
