import 'package:material_ui/material_ui.dart';

import '../../app/theme/foodlog_colors.dart';

/// Karte „Erste Schritte“ mit drei Haken. Sind alle erledigt, zeigt sie
/// „Alles bereit. Viel Freude beim Kochen!“.
class GettingStartedCard extends StatelessWidget {
  const GettingStartedCard({
    super.key,
    required this.hasRecipe,
    required this.hasPantry,
    required this.hasShopping,
    required this.onRecipe,
    required this.onPantry,
    required this.onShopping,
    required this.onHide,
  });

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
    final theme = Theme.of(context);
    final steps = [
      ('Erstes Rezept anlegen', hasRecipe, onRecipe),
      ('Vorrat erfassen', hasPantry, onPantry),
      ('Etwas auf die Einkaufsliste setzen', hasShopping, onShopping),
    ];
    final done = steps.where((step) => step.$2).length;
    final allDone = done == steps.length;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      clipBehavior: Clip.antiAlias,
      decoration: colors.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: colors.primarySoft,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      'Erste Schritte',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colors.onPrimarySoft,
                      ),
                    ),
                  ),
                ),
                Text(
                  '$done von ${steps.length}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onPrimarySoft,
                  ),
                ),
              ],
            ),
          ),
          if (allDone)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Alles bereit. Viel Freude beim Kochen!',
                style: theme.textTheme.bodyLarge,
              ),
            )
          else
            for (final (index, (label, checked, onTap)) in steps.indexed) ...[
              if (index > 0) const Divider(height: 1, indent: 56),
              Semantics(
                checked: checked,
                button: !checked,
                excludeSemantics: true,
                label: label,
                onTap: checked ? null : onTap,
                child: InkWell(
                  onTap: checked ? null : onTap,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 52),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            checked
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            color: checked
                                ? colors.primary
                                : colors.inkSecondary,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              label,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: checked ? colors.inkSecondary : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          const Divider(height: 1),
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: TextButton(
                onPressed: onHide,
                child: const Text('Ausblenden'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
