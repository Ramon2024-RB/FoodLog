import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../app/theme/foodlog_colors.dart';
import '../../data/meal_plan_storage.dart';
import '../../data/models/meal_plan_entry.dart';
import '../../data/models/recipe.dart';
import '../../domain/german_dates.dart';
import '../../domain/shelf_life.dart';
import '../../widgets/buttons.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/editor_sheet.dart';
import '../../widgets/search_field.dart';
import '../../widgets/surface_group.dart';
import '../common/recipe_widgets.dart';
import '../common/stores.dart';
import '../recipes/recipe_search.dart';

/// Auswahl eines Platzes im Essensplan: Tage dieser und der nächsten Woche,
/// je Tag Chips „Mittag“ und „Abend“.
Future<(DateTime, MealSlot)?> showSlotPicker(
  BuildContext context, {
  required String title,
  (DateTime, MealSlot)? current,
}) {
  final today = ShelfLife.dateOnly(DateTime.now());
  final monday = GermanDates.weekStart(today);
  final days = [
    for (var i = 0; i < 14; i++)
      DateTime(monday.year, monday.month, monday.day + i),
  ].where((day) => !day.isBefore(today)).toList();

  return showModalBottomSheet<(DateTime, MealSlot)>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      final colors = FoodLogColors.of(sheetContext);
      return FractionallySizedBox(
        heightFactor: 0.85,
        child: ListView(
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(sheetContext).bottom + 16,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Semantics(
                header: true,
                child: Text(title, style: theme.textTheme.headlineSmall),
              ),
            ),
            for (final day in days)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 170,
                      child: Text(
                        day == today
                            ? 'Heute, ${GermanDates.dayMonth(day)}'
                            : GermanDates.longDay(day),
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: day == today ? colors.primary : colors.ink,
                          fontWeight: day == today ? FontWeight.w700 : null,
                        ),
                      ),
                    ),
                    for (final slot in MealSlot.values)
                      ChoiceChip(
                        label: Text(slot.label),
                        tooltip: '${GermanDates.longDay(day)}, ${slot.label}',
                        selected:
                            current != null &&
                            current.$1 == day &&
                            current.$2 == slot,
                        onSelected: (_) =>
                            Navigator.pop(sheetContext, (day, slot)),
                      ),
                  ],
                ),
              ),
          ],
        ),
      );
    },
  );
}

/// Ergebnis der Rückfrage bei einem belegten Platz.
Future<MoveConflict?> askOccupied(
  BuildContext context, {
  required DateTime day,
  required MealSlot slot,
  bool allowSwap = true,
}) {
  return showDialog<MoveConflict>(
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
        if (allowSwap)
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, MoveConflict.swap),
            child: const Text('Tauschen'),
          ),
        FilledButton(
          style: destructiveButtonStyle(dialogContext),
          onPressed: () => Navigator.pop(dialogContext, MoveConflict.replace),
          child: const Text('Ersetzen'),
        ),
      ],
    ),
  );
}

/// Freitext für den Essensplan, z. B. „Reste“.
Future<String?> askFreeText(BuildContext context) => textInputDialog(
  context,
  title: 'Freitext eingeben',
  label: 'Was gibt es?',
  confirmLabel: 'Übernehmen',
  suggestions: const ['Reste', 'Auswärts', 'Bestellt'],
);

/// Editor-Sheet „Rezept wählen“: Suche, Rezept antippen, Portionen wählen,
/// speichern. Liefert `true`, wenn geplant wurde.
Future<bool> showRecipePicker(
  BuildContext context, {
  required Stores stores,
  required DateTime day,
  required MealSlot slot,
}) {
  return showEditorSheet(
    context,
    builder: (_) => _RecipePickerSheet(stores: stores, day: day, slot: slot),
  );
}

class _RecipePickerSheet extends StatefulWidget {
  const _RecipePickerSheet({
    required this.stores,
    required this.day,
    required this.slot,
  });

  final Stores stores;
  final DateTime day;
  final MealSlot slot;

  @override
  State<_RecipePickerSheet> createState() => _RecipePickerSheetState();
}

class _RecipePickerSheetState extends State<_RecipePickerSheet> {
  final TextEditingController _search = TextEditingController();
  late final List<Recipe> _recipes = widget.stores.recipes.getRecipes();
  late final Map<String, RecipePhoto> _covers = widget.stores.recipes
      .coverPhotos();
  Recipe? _selected;
  int _servings = 1;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  File? _photo(Recipe recipe) {
    final cover = _covers[recipe.id];
    return cover == null ? null : widget.stores.recipes.photoFile(cover);
  }

  Future<bool> _save() async {
    final recipe = _selected;
    if (recipe == null) return false;
    final plan = widget.stores.plan;
    final occupiedBy = plan
        .getEntries(widget.day, widget.day)
        .where((entry) => entry.slot == widget.slot)
        .firstOrNull;
    if (occupiedBy != null) {
      final choice = await askOccupied(
        context,
        day: widget.day,
        slot: widget.slot,
        allowSwap: false,
      );
      if (choice == null) return false;
    }
    try {
      plan.assignRecipe(widget.day, widget.slot, recipe, _servings);
      return true;
    } on Object catch (error) {
      debugPrint('FoodLog: Plan nicht gespeichert – $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Die Mahlzeit konnte nicht geplant werden. Bitte versuche es '
              'noch einmal.',
            ),
          ),
        );
      }
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final selected = _selected;
    final matches = RecipeSearch.filter(_recipes, _search.text);

    return EditorSheet(
      title: 'Rezept wählen',
      canSave: selected != null,
      hasChanges: selected != null,
      onSave: _save,
      children: [
        SearchField(
          controller: _search,
          hintText: 'Rezepte oder Zutaten suchen',
          autofocus: true,
          onChanged: (_) => setState(() {}),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 0),
          child: Text(
            '${GermanDates.longDay(widget.day)} · ${widget.slot.label}',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: colors.inkSecondary),
          ),
        ),
        if (selected != null) ...[
          const GroupSectionTitle(title: 'Portionen'),
          SurfaceGroup(
            children: [
              ServingsStepper(
                value: _servings,
                unit: selected.yieldUnit,
                onChanged: (value) => setState(() => _servings = value),
              ),
            ],
          ),
        ],
        const GroupSectionTitle(title: 'Rezepte'),
        if (_recipes.isEmpty)
          const GroupFooter('Lege zuerst ein Rezept an.')
        else if (matches.isEmpty)
          GroupFooter('Keine Treffer für „${_search.text.trim()}“.')
        else
          SurfaceGroup(
            dividerIndent: 84,
            children: [
              for (final recipe in matches)
                Semantics(
                  selected: recipe.id == selected?.id,
                  child: RecipeRow(
                    recipe: recipe,
                    photo: _photo(recipe),
                    trailing: recipe.id == selected?.id
                        ? Icon(Icons.check_rounded, color: colors.primary)
                        : null,
                    onTap: () => setState(() {
                      _selected = recipe;
                      _servings = recipe.yieldCount > 0 ? recipe.yieldCount : 1;
                    }),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Stepper „Ergibt“/„Portionen“ mit runden Knöpfen; für VoiceOver
/// einstellbar („Erhöhen“/„Verringern“).
class ServingsStepper extends StatelessWidget {
  const ServingsStepper({
    super.key,
    required this.value,
    required this.unit,
    required this.onChanged,
    this.label = 'Portionen',
    this.max = 99,
  });

  final int value;
  final YieldUnit unit;
  final ValueChanged<int> onChanged;
  final String label;
  final int max;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = unit.format(value);
    final stacked = useStackedLayout(context);

    final buttons = ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleStepButton(
            icon: Icons.remove_rounded,
            label: 'Verringern',
            onPressed: value > 1 ? () => onChanged(value - 1) : null,
          ),
          CircleStepButton(
            icon: Icons.add_rounded,
            label: 'Erhöhen',
            onPressed: value < max ? () => onChanged(value + 1) : null,
          ),
        ],
      ),
    );

    final labels = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.titleMedium),
        Text(text, style: theme.textTheme.bodyLarge),
      ],
    );

    return Semantics(
      label: label,
      value: text,
      increasedValue: value < max ? unit.format(value + 1) : null,
      decreasedValue: value > 1 ? unit.format(value - 1) : null,
      onIncrease: value < max ? () => onChanged(value + 1) : null,
      onDecrease: value > 1 ? () => onChanged(value - 1) : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(child: labels),
                  buttons,
                ],
              )
            : Row(
                children: [
                  Expanded(child: ExcludeSemantics(child: labels)),
                  buttons,
                ],
              ),
      ),
    );
  }
}
