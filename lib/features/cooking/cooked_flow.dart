import 'package:material_ui/material_ui.dart';

import '../../data/models/pantry_item.dart';
import '../../data/models/recipe.dart';
import '../../data/pantry_storage.dart';
import '../../data/shopping_storage.dart';
import '../../domain/cooking_deduction.dart';

/// „Gekocht“: zeigt die Vorschau des Vorratsabzugs, zieht nach Bestätigung
/// ab und bietet danach an, Aufgebrauchtes auf die Einkaufsliste zu setzen.
///
/// Liefert `true`, wenn bestätigt wurde (auch wenn nichts abzuziehen war).
Future<bool> showCookedFlow(
  BuildContext context, {
  required Recipe recipe,
  required int servings,
}) async {
  final pantryStorage = PantryStorage();
  final shoppingStorage = ShoppingStorage();
  final messenger = ScaffoldMessenger.of(context);
  final DeductionPlan plan;
  try {
    await pantryStorage.initialize();
    await shoppingStorage.initialize();
    plan = CookingDeduction.plan(recipe, servings, pantryStorage.getItems());
  } catch (error) {
    messenger.showSnackBar(
      SnackBar(content: Text('Vorrat konnte nicht geladen werden: $error')),
    );
    return false;
  }
  if (!context.mounted) return false;

  final selected = await showModalBottomSheet<List<DeductionLine>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _DeductionSheet(recipe: recipe, plan: plan),
  );
  if (selected == null) return false;

  final ConsumeResult result;
  try {
    result = pantryStorage.applyDeduction(selected);
  } catch (error) {
    messenger.showSnackBar(
      SnackBar(content: Text('Abziehen fehlgeschlagen: $error')),
    );
    return false;
  }
  if (result.staplesToShopping.isNotEmpty) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '${_names(result.staplesToShopping)} auf die Einkaufsliste gesetzt',
        ),
      ),
    );
  }
  if (result.usedUp.isEmpty || !context.mounted) return true;

  final addToList = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Aufgebraucht'),
      content: Text(
        '${_names(result.usedUp)} ${result.usedUp.length == 1 ? 'ist' : 'sind'} '
        'aufgebraucht. Auf die Einkaufsliste setzen?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Nein'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Auf die Liste'),
        ),
      ],
    ),
  );
  if (addToList == true) {
    try {
      shoppingStorage.addRestockItems(result.usedUp);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${result.usedUp.length} Artikel auf die Liste gesetzt',
          ),
        ),
      );
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Einkaufsliste nicht geändert: $error')),
      );
    }
  }
  return true;
}

String _names(List<PantryItem> items) =>
    items.map((item) => item.name).join(', ');

class _DeductionSheet extends StatefulWidget {
  const _DeductionSheet({required this.recipe, required this.plan});

  final Recipe recipe;
  final DeductionPlan plan;

  @override
  State<_DeductionSheet> createState() => _DeductionSheetState();
}

class _DeductionSheetState extends State<_DeductionSheet> {
  late final Set<DeductionLine> _selected = widget.plan.lines.toSet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plan = widget.plan;
    return FractionallySizedBox(
      heightFactor: 0.9,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'Aus dem Vorrat abziehen',
              style: theme.textTheme.titleLarge,
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                if (plan.lines.isEmpty)
                  const ListTile(
                    title: Text('Keine Zutat aus dem Vorrat betroffen.'),
                  ),
                for (final line in plan.lines)
                  CheckboxListTile(
                    value: _selected.contains(line),
                    onChanged: (value) => setState(() {
                      if (value == true) {
                        _selected.add(line);
                      } else {
                        _selected.remove(line);
                      }
                    }),
                    title: Text('${line.item.name}  −${line.amountText}'),
                    subtitle: Text(
                      line.staplesToShopping
                          ? 'Kommt auf die Einkaufsliste'
                          : line.usesUp
                          ? 'Danach aufgebraucht'
                          : 'Danach: ${line.remainingText}',
                    ),
                  ),
                if (plan.skipped.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text(
                      'Nicht abgezogen',
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  for (final skipped in plan.skipped)
                    ListTile(
                      dense: true,
                      title: Text(skipped.text),
                      subtitle: Text(skipped.reason.label),
                    ),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Abbrechen'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () =>
                          Navigator.pop(context, _selected.toList()),
                      child: Text(
                        plan.lines.isEmpty
                            ? 'Als gekocht markieren'
                            : 'Abziehen',
                      ),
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
