import 'dart:io';

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/foodlog_colors.dart';
import '../../data/models/recipe.dart';
import '../../domain/hero_meal.dart';
import '../../widgets/buttons.dart';
import '../../widgets/cooking_pot_illustration.dart';
import '../../widgets/surface_group.dart';
import '../common/recipe_widgets.dart';

/// Zustände der Hero-Karte auf „Heute“.
enum TodayHeroState {
  /// Zielmahlzeit leer, Rezepte vorhanden.
  planMeal,

  /// Zielmahlzeit leer, noch keine Rezepte.
  firstRecipe,

  /// Rezept geplant, noch nicht gekocht.
  recipePlanned,

  /// Freitext geplant, noch nicht gekocht.
  freeTextPlanned,

  /// Zielmahlzeit gekocht.
  cooked;

  static TodayHeroState of(
    HeroMeal meal, {
    required bool hasRecipes,
    required bool recipeAvailable,
  }) {
    final entry = meal.entry;
    if (entry == null) return hasRecipes ? planMeal : firstRecipe;
    if (entry.cooked) return cooked;
    return entry.hasRecipe && recipeAvailable ? recipePlanned : freeTextPlanned;
  }
}

/// Hero-Karte „Was kochen wir heute?“ für die Zielmahlzeit ([HeroMeal]).
class TodayHeroCard extends StatelessWidget {
  const TodayHeroCard({
    super.key,
    required this.greeting,
    required this.meal,
    required this.hasRecipes,
    required this.onPlan,
    required this.onCreateRecipe,
    required this.onPlanAhead,
    this.onCook,
    this.onCooked,
    this.onOpen,
    this.onActions,
    this.recipeAvailable = true,
    this.yieldUnit = YieldUnit.portions,
    this.photo,
  });

  final String greeting;
  final HeroMeal meal;
  final bool hasRecipes;

  /// `false`, wenn das geplante Rezept inzwischen gelöscht wurde.
  final bool recipeAvailable;

  /// Einheit der geplanten Menge, wie „Ergibt“ des Rezepts.
  final YieldUnit yieldUnit;

  /// Rezeptbild des geplanten Rezepts.
  final File? photo;
  final VoidCallback onPlan;
  final VoidCallback onCreateRecipe;

  /// Aktionen zum geplanten Eintrag; ohne Eintrag `null`.
  final VoidCallback? onCook;
  final VoidCallback? onCooked;
  final VoidCallback? onOpen;
  final VoidCallback? onActions;
  final VoidCallback onPlanAhead;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);
    final stacked = useStackedLayout(context);
    final state = TodayHeroState.of(
      meal,
      hasRecipes: hasRecipes,
      recipeAvailable: recipeAvailable,
    );
    final entry = meal.entry;
    final slot = meal.slot.label;

    final (String title, String subtitle) = switch (state) {
      TodayHeroState.planMeal => (
        'Was kochen wir heute?',
        '$slot ist noch frei.',
      ),
      TodayHeroState.firstRecipe => (
        'Was kochen wir heute?',
        'Leg dein erstes Rezept an, dann kannst du es hier planen.',
      ),
      TodayHeroState.recipePlanned => (
        entry!.title,
        '$slot · ${yieldUnit.format(entry.servings)}',
      ),
      TodayHeroState.freeTextPlanned => (entry!.title, slot),
      TodayHeroState.cooked => (
        'Für heute ist gekocht.',
        'Lust, schon für morgen zu planen?',
      ),
    };

    final style = smallPrimaryButtonStyle(context);
    final buttons = <Widget>[
      switch (state) {
        TodayHeroState.planMeal => FilledButton.icon(
          style: style,
          onPressed: onPlan,
          icon: const Icon(Icons.add_rounded),
          label: Text('Gericht planen', semanticsLabel: '$slot heute planen'),
        ),
        TodayHeroState.firstRecipe => FilledButton.icon(
          style: style,
          onPressed: onCreateRecipe,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Rezept anlegen'),
        ),
        TodayHeroState.recipePlanned => FilledButton.icon(
          style: style,
          onPressed: onCook,
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text(
            'Kochmodus starten',
            semanticsLabel: 'Kochmodus für ${entry!.title} starten',
          ),
        ),
        TodayHeroState.freeTextPlanned => FilledButton.icon(
          style: style,
          onPressed: onCooked,
          icon: const Icon(Icons.check_rounded),
          label: Text('Gekocht', semanticsLabel: '${entry!.title} gekocht'),
        ),
        TodayHeroState.cooked => FilledButton.icon(
          style: style,
          onPressed: onPlanAhead,
          icon: const Icon(Icons.calendar_month_rounded),
          label: const Text('Morgen planen'),
        ),
      },
      if (state == TodayHeroState.recipePlanned)
        TextButton(
          // Auf primarySoft steht Text immer in onPrimarySoft.
          style: TextButton.styleFrom(foregroundColor: colors.onPrimarySoft),
          onPressed: onCooked,
          child: Text('Gekocht', semanticsLabel: '${entry!.title} gekocht'),
        ),
    ];

    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          container: true,
          header: true,
          label: '$greeting. $title',
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onPrimarySoft,
                ),
              ),
              Text(
                title,
                maxLines: state == TodayHeroState.recipePlanned ? 2 : null,
                overflow: state == TodayHeroState.recipePlanned
                    ? TextOverflow.ellipsis
                    : null,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: colors.onPrimarySoft,
                  fontStyle: state == TodayHeroState.freeTextPlanned
                      ? FontStyle.italic
                      : null,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Semantics(
          container: true,
          label: state == TodayHeroState.recipePlanned
              ? '$slot, ${entry!.title}, ${yieldUnit.format(entry.servings)}'
              : subtitle,
          excludeSemantics: true,
          child: Text(
            subtitle,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onPrimarySoft,
            ),
          ),
        ),
      ],
    );

    final Widget art = state == TodayHeroState.recipePlanned && photo != null
        ? RecipeThumb(photo: photo, size: 64)
        : const CookingPotIllustration(size: 88);

    final head = stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [art, const SizedBox(height: 12), texts],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: texts),
              const SizedBox(width: 12),
              art,
            ],
          );

    final VoidCallback? onTap = switch (state) {
      TodayHeroState.recipePlanned => onOpen,
      TodayHeroState.freeTextPlanned => onActions,
      _ => null,
    };
    final planned =
        state == TodayHeroState.recipePlanned ||
        state == TodayHeroState.freeTextPlanned;

    final buttonArea = stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, button) in buttons.indexed) ...[
                if (index > 0) const SizedBox(height: 8),
                button,
              ],
            ],
          )
        : Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: buttons,
          );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        customSemanticsActions: planned && onActions != null
            ? {const CustomSemanticsAction(label: 'Aktionen'): onActions!}
            : null,
        child: Material(
          color: colors.primarySoft,
          borderRadius: BorderRadius.circular(FoodLogRadius.xl),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            onLongPress: state == TodayHeroState.recipePlanned
                ? onActions
                : null,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [head, const SizedBox(height: 16), buttonArea],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
