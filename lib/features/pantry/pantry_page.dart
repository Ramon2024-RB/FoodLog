import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/pantry_item.dart';
import '../../domain/ingredient_names.dart';
import '../../domain/shelf_life.dart';
import '../../widgets/buttons.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/large_title_scaffold.dart';
import '../../widgets/search_field.dart';
import '../../widgets/surface_group.dart';
import '../../widgets/swipe_row.dart';
import '../common/data_page.dart';
import 'pantry_actions.dart';
import 'pantry_editor_sheet.dart';
import 'pantry_row.dart';

/// Tab „Vorrat“: Abschnitte nach Haltbarkeit, Suche, Wischen für
/// „Aufgebraucht“ und Löschen.
class PantryPage extends StatefulWidget {
  const PantryPage({super.key, required this.scrollController});

  final ScrollController scrollController;

  @override
  State<PantryPage> createState() => _PantryPageState();
}

class _PantryPageState extends State<PantryPage> with DataPage {
  final TextEditingController _search = TextEditingController();
  List<PantryItem> _items = [];

  @override
  void readData() {
    _items = stores.pantry.getItems();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    await showPantryEditor(context, stores: stores);
  }

  @override
  Widget build(BuildContext context) {
    return LargeTitleScaffold(
      title: 'Vorrat',
      controller: widget.scrollController,
      actions: [RoundAddButton(label: 'Vorrat hinzufügen', onPressed: _add)],
      slivers: [
        if (loading)
          const SliverFillRemaining(
            child: Center(child: CircularProgressIndicator()),
          )
        else if (loadFailed)
          SliverFillRemaining(
            child: LoadErrorState(
              text:
                  'Der Vorrat konnte nicht geladen werden. Bitte versuche es '
                  'noch einmal.',
              error: loadError,
              onRetry: retry,
            ),
          )
        else if (_items.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.kitchen_rounded,
              title: 'Dein Vorrat ist leer',
              text:
                  'Erfasse, was du zu Hause hast. FoodLog erinnert dich, '
                  'bevor etwas abläuft.',
              actions: [
                FilledButton(
                  onPressed: _add,
                  child: const Text('Vorrat hinzufügen'),
                ),
              ],
            ),
          )
        else
          SliverList.list(children: _content()),
      ],
    );
  }

  List<Widget> _content() {
    final today = ShelfLife.dateOnly(DateTime.now());
    final query = IngredientNames.key(_search.text);
    final rawQuery = _search.text.trim().toLowerCase();
    final visible = query.isEmpty && rawQuery.isEmpty
        ? _items
        : _items
              .where(
                (item) =>
                    item.name.toLowerCase().contains(rawQuery) ||
                    (query.isNotEmpty &&
                        IngredientNames.key(item.name).contains(query)),
              )
              .toList();

    final unsafe = <PantryItem>[];
    final soon = <PantryItem>[];
    final rest = <PantryItem>[];
    final emptyStaples = <PantryItem>[];
    for (final item in visible) {
      if (item.quantity <= 0) {
        if (item.staple) emptyStaples.add(item);
        continue;
      }
      final info = ShelfLife.of(item, today);
      if (info.level == ExpiryLevel.useByExpired) {
        unsafe.add(item);
      } else if (info.isExpired || info.isDueSoon) {
        soon.add(item);
      } else {
        rest.add(item);
      }
    }
    final soonSorted = ShelfLife.expiringSoon(soon, today);
    int byName(PantryItem a, PantryItem b) =>
        a.name.toLowerCase().compareTo(b.name.toLowerCase());
    rest.sort(byName);
    emptyStaples.sort(byName);

    final search = SearchField(
      controller: _search,
      hintText: 'Vorrat durchsuchen',
      onChanged: (_) => setState(() {}),
    );
    if (visible.isEmpty) {
      return [search, NoResultsState(query: _search.text.trim())];
    }
    return [
      search,
      if (unsafe.isNotEmpty) ..._section('Nicht mehr verzehren', unsafe, today),
      if (soonSorted.isNotEmpty)
        ..._section('Bald verbrauchen', soonSorted, today),
      if (rest.isNotEmpty) ..._section('Vorrat', rest, today),
      if (emptyStaples.isNotEmpty)
        ..._section('Immer im Haus – aufgebraucht', emptyStaples, today),
    ];
  }

  List<Widget> _section(String title, List<PantryItem> items, DateTime today) {
    return [
      GroupSectionTitle(title: title),
      SurfaceGroup(
        dividerIndent: 16,
        children: [for (final item in items) _row(item, today)],
      ),
    ];
  }

  Widget _row(PantryItem item, DateTime today) {
    void useUp() {
      useUpPantryItem(context, stores, item);
      refresh();
    }

    void delete() {
      deletePantryItem(context, stores, item);
      refresh();
    }

    return SwipeRow(
      key: ValueKey('pantry-${item.id}'),
      onDelete: delete,
      startAction: item.quantity > 0
          ? SwipeAction(
              label: 'Aufgebraucht',
              icon: Icons.check_circle_rounded,
              onSwipe: useUp,
            )
          : null,
      child: PantryRow(
        item: item,
        today: today,
        onTap: () => showPantryEditor(context, stores: stores, item: item),
        onLongPress: () => showPantryActions(context, stores, item),
        actions: {
          if (item.quantity > 0)
            const CustomSemanticsAction(label: 'Aufgebraucht'): useUp,
          const CustomSemanticsAction(label: 'Löschen'): delete,
        },
      ),
    );
  }
}
