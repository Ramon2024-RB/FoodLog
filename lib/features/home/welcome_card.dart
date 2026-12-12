import 'package:material_ui/material_ui.dart';

import '../../app/theme/foodlog_colors.dart';
import '../../widgets/buttons.dart';
import '../../widgets/cooking_pot_illustration.dart';
import '../../widgets/surface_group.dart';

/// Willkommenskarte auf „Heute“ mit Gruß, Fortschritt und drei ersten
/// Schritten. Sind alle erledigt, zeigt sie einmal „Alles bereit“.
class WelcomeCard extends StatelessWidget {
  const WelcomeCard({
    super.key,
    required this.greeting,
    required this.hasRecipe,
    required this.hasPantry,
    required this.hasShopping,
    required this.onRecipe,
    required this.onPantry,
    required this.onShopping,
    required this.onHide,
  });

  final String greeting;
  final bool hasRecipe;
  final bool hasPantry;
  final bool hasShopping;
  final VoidCallback onRecipe;
  final VoidCallback onPantry;
  final VoidCallback onShopping;
  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final steps = [
      (Icons.menu_book_rounded, 'Erstes Rezept anlegen', hasRecipe, onRecipe),
      (Icons.kitchen_rounded, 'Vorrat erfassen', hasPantry, onPantry),
      (
        Icons.shopping_cart_rounded,
        'Etwas auf die Einkaufsliste setzen',
        hasShopping,
        onShopping,
      ),
    ];
    final done = steps.where((step) => step.$3).length;
    final allDone = done == steps.length;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      clipBehavior: Clip.antiAlias,
      decoration: colors.card(radius: FoodLogRadius.xl),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, allDone ? 20 : 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Head(
                    greeting: greeting,
                    title: allDone
                        ? 'Alles bereit'
                        : 'Willkommen in deiner Küche',
                    text: allDone
                        ? 'Viel Freude beim Kochen!'
                        : 'Drei kleine Schritte, dann weiß FoodLog, was du '
                              'kochen kannst.',
                  ),
                  if (!allDone) ...[
                    const SizedBox(height: 16),
                    _Progress(done: done, total: steps.length),
                    const SizedBox(height: 12),
                    for (final (index, (icon, label, checked, onTap))
                        in steps.indexed) ...[
                      if (index > 0) const Divider(height: 1, indent: 48),
                      _StepRow(
                        icon: icon,
                        label: label,
                        checked: checked,
                        onTap: onTap,
                      ),
                    ],
                  ],
                ],
              ),
            ),
            const Divider(height: 1),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: TextButton(
                  style: subtleTextButtonStyle(context),
                  onPressed: onHide,
                  child: const Text('Ausblenden'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gruß, Titel und Text mit Kochtopf rechts (bei großer Schrift darüber).
class _Head extends StatelessWidget {
  const _Head({
    required this.greeting,
    required this.title,
    required this.text,
  });

  final String greeting;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          greeting,
          style: theme.textTheme.labelMedium?.copyWith(
            color: colors.inkSecondary,
          ),
        ),
        Semantics(
          header: true,
          child: Text(title, style: theme.textTheme.headlineSmall),
        ),
        const SizedBox(height: 4),
        Text(
          text,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.inkSecondary,
          ),
        ),
      ],
    );
    const pot = CookingPotIllustration(size: 64);

    if (useStackedLayout(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [pot, const SizedBox(height: 12), texts],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: texts),
        const SizedBox(width: 12),
        pot,
      ],
    );
  }
}

/// Drei Fortschritts-Segmente und „1 von 3“ (bei großer Schrift darüber).
class _Progress extends StatelessWidget {
  const _Progress({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final bar = Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Container(
              height: 6,
              decoration: BoxDecoration(
                color: i < done ? colors.herb : colors.line,
                borderRadius: BorderRadius.circular(FoodLogRadius.pill),
              ),
            ),
          ),
        ],
      ],
    );
    final count = Text(
      '$done von $total',
      style: Theme.of(context).textTheme.labelMedium
          ?.copyWith(color: colors.inkSecondary),
    );

    return Semantics(
      container: true,
      label: '$done von $total Schritten erledigt',
      excludeSemantics: true,
      child: useStackedLayout(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [count, const SizedBox(height: 8), bar],
            )
          : Row(
              children: [
                Expanded(child: bar),
                const SizedBox(width: 12),
                count,
              ],
            ),
    );
  }
}

/// Ein Schritt: offen mit Kachel und Chevron, erledigt mit grünem Haken.
class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.icon,
    required this.label,
    required this.checked,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool checked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);

    return Semantics(
      checked: checked,
      button: !checked,
      excludeSemantics: true,
      label: label,
      onTap: checked ? null : onTap,
      child: InkWell(
        onTap: checked ? null : onTap,
        borderRadius: BorderRadius.circular(FoodLogRadius.tile),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                IconTile(
                  icon: checked ? Icons.check_rounded : icon,
                  size: 36,
                  tone: checked ? IconTileTone.herb : IconTileTone.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: checked ? colors.inkSecondary : null,
                        ),
                      ),
                      if (checked)
                        Text(
                          'Erledigt',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.inkSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                if (!checked) const ListChevron(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
