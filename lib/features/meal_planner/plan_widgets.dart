import 'dart:io';

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/foodlog_colors.dart';
import '../../data/models/meal_plan_entry.dart';
import '../../data/models/recipe.dart';
import '../../widgets/buttons.dart';
import '../../widgets/surface_group.dart';
import '../common/recipe_widgets.dart';

/// Ein Platz im Essensplan (Mittag oder Abend): leer mit Plus-Knopf,
/// Rezept mit Bild 44 und geplanter Menge, Freitext kursiv, gekocht mit Haken.
class PlanSlotRow extends StatelessWidget {
  const PlanSlotRow({
    super.key,
    required this.slot,
    required this.entry,
    required this.addLabel,
    required this.onAdd,
    this.photo,
    this.recipeAvailable = true,
    this.yieldUnit = YieldUnit.portions,
    this.emptyText,
    this.onTap,
    this.onLongPress,
    this.actions,
    this.onCook,
    this.onCooked,
    this.tiles = false,
    this.showActions = true,
  });

  final MealSlot slot;
  final MealPlanEntry? entry;
  final File? photo;

  /// `false`, wenn das Rezept inzwischen gelöscht wurde.
  final bool recipeAvailable;

  /// Einheit der geplanten Menge, wie „Ergibt“ des Rezepts.
  final YieldUnit yieldUnit;

  /// Text für einen leeren Platz; ohne Angabe die Tageszeit.
  final String? emptyText;

  /// Label des Plus-Knopfs, z. B. „Mittag am Montag planen“.
  final String addLabel;
  final VoidCallback onAdd;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Map<CustomSemanticsAction, VoidCallback>? actions;

  /// Mit [onCook]/[onCooked] erscheint unter offenen Einträgen eine
  /// Aktionszeile („Kochmodus starten“, „Gekocht“).
  final VoidCallback? onCook;
  final VoidCallback? onCooked;

  /// Darstellung auf „Heute“: Kacheln 44 mit Tageszeit- bzw. Gericht-Symbol,
  /// leere Plätze mit Tonal-Button „Planen“.
  final bool tiles;

  /// `false` blendet Aktionszeile und „Gekocht“ aus, z. B. wenn die Hero-Karte
  /// dieselben Buttons schon zeigt.
  final bool showActions;

  /// Kachel 44 (Radius 12) für die Darstellung auf „Heute“.
  static Widget _tile(
    IconData icon, {
    IconTileTone tone = IconTileTone.primary,
  }) => IconTile(icon: icon, size: 44, radius: FoodLogRadius.tile, tone: tone);

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);
    final entry = this.entry;

    if (entry == null && tiles) {
      return GroupRow(
        leading: _tile(
          slot == MealSlot.lunch
              ? Icons.wb_sunny_rounded
              : Icons.dark_mode_rounded,
        ),
        overline: slot.label,
        title: emptyText ?? slot.label,
        titleStyle: theme.textTheme.titleMedium?.copyWith(
          color: colors.inkSecondary,
        ),
        showChevron: false,
        onTap: onAdd,
        semanticLabel: '${slot.label}, nichts geplant',
        // Bei großer Schrift passt „Planen“ nicht mehr neben den Titel.
        stackTrailing: true,
        trailing: FilledButton.icon(
          style: tonalButtonStyle(context, compact: true),
          onPressed: onAdd,
          icon: const Icon(Icons.add_rounded),
          label: Text('Planen', semanticsLabel: addLabel),
        ),
      );
    }

    if (entry == null) {
      return GroupRow(
        // Gleiche Einrückung wie belegte Plätze mit Bild.
        leading: const SizedBox(width: 44),
        overline: emptyText == null ? null : slot.label,
        title: emptyText ?? slot.label,
        titleStyle: theme.textTheme.titleMedium?.copyWith(
          color: colors.inkSecondary,
        ),
        showChevron: false,
        onTap: onAdd,
        semanticLabel: '${slot.label}, nichts geplant',
        trailing: IconButton(
          tooltip: addLabel,
          onPressed: onAdd,
          icon: Icon(Icons.add_rounded, color: colors.primary),
        ),
      );
    }

    final isRecipe = entry.recipeId != null && recipeAvailable;
    // Freitext: „Gekocht“ steht direkt in der Zeile; bei großer Schrift
    // darunter als Tonal-Button in der Aktionszeile.
    final stacked = useStackedLayout(context);
    final inlineCooked =
        showActions &&
        !isRecipe &&
        !entry.cooked &&
        onCooked != null &&
        !stacked;
    final Widget leading = switch ((entry.cooked, isRecipe, tiles)) {
      (true, _, true) => _tile(Icons.check_rounded, tone: IconTileTone.herb),
      (true, _, false) => SizedBox(
        width: 44,
        height: 44,
        child: Icon(Icons.check_circle_rounded, color: colors.herb),
      ),
      (false, true, true) when photo == null => _tile(Icons.restaurant_rounded),
      (false, true, _) => RecipeThumb(photo: photo, size: 44),
      (false, false, true) => _tile(Icons.restaurant_rounded),
      (false, false, false) => const SizedBox(width: 44),
    };
    final row = GroupRow(
      leading: leading,
      overline: slot.label,
      title: entry.title,
      subtitle: entry.cooked ? 'Gekocht' : null,
      titleStyle: theme.textTheme.titleMedium?.copyWith(
        color: entry.cooked ? colors.inkSecondary : null,
        fontStyle: isRecipe ? null : FontStyle.italic,
      ),
      value: isRecipe ? yieldUnit.formatShort(entry.servings) : null,
      showChevron: isRecipe,
      trailing: inlineCooked
          ? TextButton(
              onPressed: onCooked,
              child: Text('Gekocht', semanticsLabel: '${entry.title} gekocht'),
            )
          : null,
      onTap: onTap,
      onLongPress: onLongPress,
      customSemanticsActions: actions,
      semanticLabel: [
        slot.label,
        entry.title,
        if (isRecipe) yieldUnit.format(entry.servings),
        if (entry.cooked) 'gekocht',
      ].join(', '),
    );
    final actionRow =
        showActions &&
        !entry.cooked &&
        !inlineCooked &&
        ((isRecipe && onCook != null) || onCooked != null);
    if (!actionRow) return row;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        Padding(
          padding: const EdgeInsets.fromLTRB(72, 0, 8, 12),
          child: Wrap(
            spacing: 0,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (isRecipe && onCook != null)
                FilledButton.icon(
                  style: tonalButtonStyle(context).copyWith(
                    padding: const WidgetStatePropertyAll(
                      EdgeInsets.symmetric(horizontal: 14),
                    ),
                  ),
                  onPressed: onCook,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    'Kochmodus starten',
                    semanticsLabel: 'Kochmodus für ${entry.title} starten',
                  ),
                ),
              if (onCooked != null && isRecipe)
                TextButton(
                  onPressed: onCooked,
                  child: Text(
                    'Gekocht',
                    semanticsLabel: '${entry.title} gekocht',
                  ),
                )
              else if (onCooked != null)
                FilledButton.icon(
                  style: tonalButtonStyle(context),
                  onPressed: onCooked,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(
                    'Gekocht',
                    semanticsLabel: '${entry.title} gekocht',
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
