import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/foodlog_colors.dart';
import '../../data/models/pantry_item.dart';
import '../../widgets/buttons.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/feedback.dart';
import '../../widgets/large_title_scaffold.dart';
import '../../widgets/surface_group.dart';
import '../../widgets/swipe_row.dart';
import '../common/data_page.dart';
import 'pantry_editor_sheet.dart';
import 'pantry_row.dart';

/// „Immer im Haus“: Grundvorrat mit Status. Wischen entfernt nur die
/// Markierung, der Artikel bleibt im Vorrat.
class StaplesPage extends StatefulWidget {
  const StaplesPage({super.key});

  @override
  State<StaplesPage> createState() => _StaplesPageState();
}

class _StaplesPageState extends State<StaplesPage> with DataPage {
  List<PantryItem> _staples = [];

  @override
  void readData() {
    _staples = stores.pantry.getItems().where((item) => item.staple).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  Future<void> _add() async {
    await showPantryEditor(context, stores: stores, staple: true);
  }

  void _unmark(PantryItem item) {
    try {
      stores.pantry.setStaple(item, false);
    } on Object catch (error) {
      showFailure(context, saveFailedText, error: error);
      return;
    }
    refresh();
    showUndoMessage(
      context,
      '„${item.name}“ ist nicht mehr immer im Haus',
      onUndo: () {
        try {
          stores.pantry.setStaple(item, true);
        } on Object catch (error) {
          debugPrint('FoodLog: Markierung nicht wiederhergestellt – $error');
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    return LargeTitleScaffold(
      title: 'Immer im Haus',
      leading: const BackButton(),
      actions: [
        RoundAddButton(label: 'Grundvorrat hinzufügen', onPressed: _add),
      ],
      slivers: [
        if (loading)
          const SliverFillRemaining(
            child: Center(child: CircularProgressIndicator()),
          )
        else if (loadFailed)
          SliverFillRemaining(
            child: LoadErrorState(
              text:
                  'Der Grundvorrat konnte nicht geladen werden. Bitte versuche '
                  'es noch einmal.',
              error: loadError,
              onRetry: retry,
            ),
          )
        else if (_staples.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.push_pin_rounded,
              title: 'Noch kein Grundvorrat',
              text:
                  'Lege fest, was nie ausgehen soll. Fehlt ein Artikel, setzt '
                  'FoodLog ihn auf die Einkaufsliste.',
              actions: [
                FilledButton(
                  onPressed: _add,
                  child: const Text('Grundvorrat hinzufügen'),
                ),
              ],
            ),
          )
        else
          SliverList.list(
            children: [
              const SizedBox(height: 8),
              SurfaceGroup(
                dividerIndent: 16,
                children: [
                  for (final item in _staples)
                    SwipeRow(
                      key: ValueKey('staple-${item.id}'),
                      deleteLabel: 'Entfernen',
                      onDelete: () => _unmark(item),
                      child: GroupRow(
                        title: item.name,
                        subtitle: pantryDetails(item),
                        showChevron: false,
                        onTap: () => showPantryEditor(
                          context,
                          stores: stores,
                          item: item,
                        ),
                        customSemanticsActions: {
                          const CustomSemanticsAction(
                            label: 'Nicht mehr immer im Haus',
                          ): () =>
                              _unmark(item),
                        },
                        semanticLabel:
                            '${item.name}, '
                            '${item.quantity > 0 ? 'vorrätig' : 'fehlt'}',
                        trailing: Text(
                          item.quantity > 0 ? 'vorrätig' : 'fehlt',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: item.quantity > 0
                                    ? colors.primary
                                    : colors.warning,
                              ),
                        ),
                      ),
                    ),
                ],
              ),
              const GroupFooter(
                'Wischen entfernt nur die Markierung. Der Artikel bleibt im '
                'Vorrat.',
              ),
            ],
          ),
      ],
    );
  }
}
