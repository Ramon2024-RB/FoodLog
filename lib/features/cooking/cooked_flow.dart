import 'package:material_ui/material_ui.dart';

import '../../app/theme/foodlog_colors.dart';
import '../../data/models/recipe.dart';
import '../../data/pantry_storage.dart';
import '../../domain/cooking_deduction.dart';
import '../../widgets/editor_sheet.dart';
import '../../widgets/feedback.dart';
import '../../widgets/surface_group.dart';
import '../common/stores.dart';
import '../shopping/shopping_preview_sheet.dart';

/// „Gekocht“: Vorschau des Vorratsabzugs („Aus dem Vorrat abziehen“),
/// danach Abzug. Aufgebrauchte Artikel lassen sich per SnackBar auf die
/// Einkaufsliste setzen; Grundvorrat kommt automatisch darauf.
///
/// Liefert `true`, wenn bestätigt wurde (auch wenn nichts abzuziehen war).
Future<bool> showCookedFlow(
  BuildContext context, {
  required Recipe recipe,
  required int servings,
}) async {
  final stores = Stores();
  final messenger = ScaffoldMessenger.of(context);
  final DeductionPlan plan;
  try {
    await stores.open();
    plan = CookingDeduction.plan(recipe, servings, stores.pantry.getItems());
  } on Object catch (error) {
    if (context.mounted) {
      showFailure(
        context,
        'Der Vorrat konnte nicht geladen werden. Bitte versuche es noch '
        'einmal.',
        error: error,
      );
    }
    return false;
  }
  if (!context.mounted) return false;

  ConsumeResult? result;
  final saved = await showEditorSheet(
    context,
    builder: (_) => _DeductionSheet(
      plan: plan,
      onApply: (lines) => result = stores.pantry.applyDeduction(lines),
    ),
  );
  if (!saved) return false;

  final applied = result;
  if (applied == null) return true;
  if (applied.staplesToShopping.isNotEmpty) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '${_names(applied.staplesToShopping.map((item) => item.name))} '
          'auf die Einkaufsliste gesetzt',
        ),
      ),
    );
  } else if (applied.usedUp.isNotEmpty) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '${_names(applied.usedUp.map((item) => item.name))} '
          '${applied.usedUp.length == 1 ? 'ist' : 'sind'} aufgebraucht',
        ),
        action: SnackBarAction(
          label: 'Auf die Liste',
          onPressed: () {
            try {
              stores.shopping.addRestockItems(applied.usedUp);
            } on Object catch (error) {
              debugPrint('FoodLog: Einkaufsliste nicht geändert – $error');
            }
          },
        ),
      ),
    );
  }
  return true;
}

String _names(Iterable<String> names) => names.join(', ');

class _DeductionSheet extends StatefulWidget {
  const _DeductionSheet({required this.plan, required this.onApply});

  final DeductionPlan plan;
  final void Function(List<DeductionLine> lines) onApply;

  @override
  State<_DeductionSheet> createState() => _DeductionSheetState();
}

class _DeductionSheetState extends State<_DeductionSheet> {
  late final Set<DeductionLine> _selected = widget.plan.lines.toSet();

  Future<bool> _save() async {
    try {
      widget.onApply(widget.plan.lines.where(_selected.contains).toList());
      return true;
    } on Object catch (error) {
      if (mounted) {
        showFailure(
          context,
          'Der Vorrat konnte nicht geändert werden. Bitte versuche es noch '
          'einmal.',
          error: error,
        );
      }
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final plan = widget.plan;
    final notInPantry = plan.skipped
        .where((item) => item.reason == SkipReason.notInPantry)
        .toList();
    final otherSkipped = plan.skipped
        .where((item) => item.reason != SkipReason.notInPantry)
        .toList();

    return EditorSheet(
      title: 'Aus dem Vorrat abziehen',
      saveLabel: plan.lines.isEmpty ? 'Gekocht' : 'Abziehen',
      onSave: _save,
      children: [
        if (plan.lines.isEmpty)
          const GroupFooter(
            'Keine Zutat aus dem Vorrat betroffen. Mit „Gekocht“ wird das '
            'Gericht nur abgehakt.',
          )
        else ...[
          const GroupSectionTitle(title: 'Aus dem Vorrat'),
          SurfaceGroup(
            children: [
              for (final line in plan.lines)
                CheckRow(
                  title: '${line.item.name} −${line.amountText}',
                  subtitle: line.staplesToShopping
                      ? 'Kommt auf die Einkaufsliste'
                      : line.usesUp
                      ? 'Danach aufgebraucht'
                      : 'Danach: ${line.remainingText}',
                  subtitleColor: line.staplesToShopping ? colors.warning : null,
                  checked: _selected.contains(line),
                  onChanged: (value) => setState(() {
                    if (value) {
                      _selected.add(line);
                    } else {
                      _selected.remove(line);
                    }
                  }),
                ),
            ],
          ),
        ],
        if (notInPantry.isNotEmpty) ...[
          const GroupSectionTitle(title: 'Nicht im Vorrat'),
          SurfaceGroup(
            dividerIndent: 16,
            children: [
              for (final item in notInPantry)
                GroupRow(title: item.text, minHeight: 52),
            ],
          ),
        ],
        if (otherSkipped.isNotEmpty) ...[
          const GroupSectionTitle(title: 'Wird nicht abgezogen'),
          SurfaceGroup(
            dividerIndent: 16,
            children: [
              for (final item in otherSkipped)
                GroupRow(
                  title: item.text,
                  subtitle: item.reason.label,
                  minHeight: 52,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// „Gekocht“ mit Vorratsabzug; hakt danach den Plan-Eintrag [planEntryId]
/// ab. Liefert `true`, wenn bestätigt wurde.
Future<bool> markCooked(
  BuildContext context, {
  required Recipe recipe,
  required int servings,
  String? planEntryId,
}) async {
  final confirmed = await showCookedFlow(
    context,
    recipe: recipe,
    servings: servings,
  );
  if (!confirmed || planEntryId == null) return confirmed;
  try {
    final stores = Stores();
    await stores.open();
    stores.plan.setCooked(planEntryId, true);
  } on Object catch (error) {
    if (context.mounted) showFailure(context, saveFailedText, error: error);
  }
  return true;
}
