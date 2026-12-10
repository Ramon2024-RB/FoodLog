import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/foodlog_colors.dart';
import '../../data/models/pantry_item.dart';
import '../../data/models/shopping_item.dart';
import '../../data/shopping_storage.dart';
import '../../domain/departments.dart';
import '../../domain/ingredient_names.dart';
import '../../domain/quantity.dart';
import '../../domain/shopping_input.dart';
import '../../widgets/buttons.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/feedback.dart';
import '../../widgets/large_title_scaffold.dart';
import '../../widgets/surface_group.dart';
import '../../widgets/swipe_row.dart';
import '../common/data_page.dart';
import 'shopping_item_sheets.dart';

/// Tab „Einkauf“: Eingabe oben, Artikel nach Abteilung, „Immer im Haus –
/// fehlt“ und einklappbarer Abschnitt „Erledigt“.
class ShoppingPage extends StatefulWidget {
  const ShoppingPage({super.key, required this.scrollController});

  final ScrollController scrollController;

  /// So lange bleibt ein abgehakter Artikel an seinem Platz.
  static const Duration completeDelay = Duration(seconds: 1);

  @override
  State<ShoppingPage> createState() => _ShoppingPageState();
}

enum _MenuAction { clearCompleted, deleteAll }

enum _ClearChoice { toPantry, remove }

class _ShoppingPageState extends State<ShoppingPage> with DataPage {
  final TextEditingController _input = TextEditingController();
  final FocusNode _inputFocus = FocusNode();
  List<ShoppingItem> _items = [];
  List<PantryItem> _missingStaples = [];

  /// Gerade abgehakte Artikel, die noch kurz an ihrem Platz bleiben.
  final Map<String, Timer> _settling = {};
  bool _showCompleted = true;

  @override
  void readData() {
    _items = stores.shopping.getItems();
    final openKeys = {
      for (final item in _items)
        if (!item.completed) IngredientNames.key(item.name),
    };
    // Grundvorrat mit Menge 0, der nicht offen auf der Liste steht.
    _missingStaples = stores.pantry
        .getItems()
        .where((item) => item.staple && item.quantity <= 0)
        .where((item) => !openKeys.contains(IngredientNames.key(item.name)))
        .toList();
  }

  @override
  void dispose() {
    for (final timer in _settling.values) {
      timer.cancel();
    }
    _input.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  void _run(void Function() action) {
    try {
      action();
      refresh();
    } on Object catch (error) {
      showFailure(context, saveFailedText, error: error);
    }
  }

  void _submit() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final parsed = ShoppingInput.parse(text);
    _run(
      () => stores.shopping.add(
        name: parsed.name,
        quantity: parsed.quantity,
        unit: parsed.unit,
      ),
    );
    _input.clear();
    _inputFocus.requestFocus();
    setState(() {});
  }

  void _toggle(ShoppingItem item) {
    HapticFeedback.selectionClick();
    final completed = !item.completed;
    _run(() => stores.shopping.setCompleted(item.id, completed));
    _settling.remove(item.id)?.cancel();
    if (completed) {
      _settling[item.id] = Timer(ShoppingPage.completeDelay, () {
        if (!mounted) return;
        setState(() => _settling.remove(item.id));
      });
    }
  }

  void _delete(ShoppingItem item) {
    _run(() => stores.shopping.delete(item.id));
    showUndoMessage(
      context,
      '„${item.name}“ gelöscht',
      onUndo: () => _run(() => stores.shopping.restore(item)),
    );
  }

  Future<void> _changeDepartment(ShoppingItem item) async {
    final department = await showOptionsSheet<Department>(
      context,
      title: 'Abteilung ändern',
      options: [
        for (final department in Department.values)
          SheetOption(
            value: department,
            label: department.label,
            selected: department == item.department,
          ),
      ],
    );
    if (department == null || !mounted) return;
    _run(() => stores.shopping.setDepartment(item, department));
  }

  Future<void> _itemActions(ShoppingItem item) async {
    final action = await showOptionsSheet<String>(
      context,
      title: item.name,
      options: const [
        SheetOption(
          value: 'edit',
          label: 'Bearbeiten',
          icon: Icons.edit_rounded,
        ),
        SheetOption(
          value: 'department',
          label: 'Abteilung ändern',
          icon: Icons.storefront_rounded,
        ),
        SheetOption(
          value: 'delete',
          label: 'Löschen',
          icon: Icons.delete_outline_rounded,
          destructive: true,
        ),
      ],
    );
    if (action == null || !mounted) return;
    switch (action) {
      case 'edit':
        await showShoppingItemEditor(
          context,
          storage: stores.shopping,
          item: item,
        );
      case 'department':
        await _changeDepartment(item);
      case 'delete':
        _delete(item);
    }
  }

  void _addStaple(PantryItem item) {
    _run(() => stores.shopping.addRestockItems([item]));
  }

  Future<void> _onMenu(_MenuAction action) async {
    switch (action) {
      case _MenuAction.clearCompleted:
        await _clearCompleted();
      case _MenuAction.deleteAll:
        await _deleteAll();
    }
  }

  Future<void> _clearCompleted() async {
    final completed = _items.where((item) => item.completed).toList();
    if (completed.isEmpty) {
      showMessage(context, 'Keine erledigten Artikel.');
      return;
    }
    final choice = await showOptionsSheet<_ClearChoice>(
      context,
      title: 'Erledigte entfernen',
      options: const [
        SheetOption(
          value: _ClearChoice.toPantry,
          label: 'In den Vorrat übernehmen',
          icon: Icons.kitchen_rounded,
        ),
        SheetOption(
          value: _ClearChoice.remove,
          label: 'Nur entfernen',
          icon: Icons.remove_done_rounded,
        ),
      ],
    );
    if (choice == null || !mounted) return;
    switch (choice) {
      case _ClearChoice.remove:
        _run(stores.shopping.deleteCompleted);
        showUndoMessage(
          context,
          completed.length == 1
              ? '1 Artikel entfernt'
              : '${completed.length} Artikel entfernt',
          onUndo: () => _run(() {
            for (final item in completed) {
              stores.shopping.restore(item);
            }
          }),
        );
      case _ClearChoice.toPantry:
        final fresh = completed
            .where((item) => item.department.isFresh)
            .toList();
        final Map<String, PurchaseDate>? dates = fresh.isEmpty
            ? const {}
            : await askPurchaseDates(context, fresh);
        if (dates == null || !mounted) return;
        try {
          final count = stores.shopping.transferCompletedToPantry(dates: dates);
          refresh();
          showMessage(
            context,
            count == 1
                ? '1 Artikel in den Vorrat übernommen'
                : '$count Artikel in den Vorrat übernommen',
          );
        } on Object catch (error) {
          showFailure(
            context,
            'Die Artikel konnten nicht in den Vorrat übernommen werden. '
            'Bitte versuche es noch einmal.',
            error: error,
          );
        }
    }
  }

  Future<void> _deleteAll() async {
    final items = List.of(_items);
    if (items.isEmpty) return;
    final confirmed = await confirmDialog(
      context,
      title: 'Alle Artikel löschen?',
      confirmLabel: 'Alle löschen',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    _run(stores.shopping.deleteAll);
    showUndoMessage(
      context,
      'Einkaufsliste geleert',
      onUndo: () => _run(() {
        for (final item in items) {
          stores.shopping.restore(item);
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    return LargeTitleScaffold(
      title: 'Einkauf',
      controller: widget.scrollController,
      actions: [
        PopupMenuButton<_MenuAction>(
          tooltip: 'Weitere Aktionen',
          icon: const Icon(Icons.more_horiz_rounded),
          onSelected: _onMenu,
          itemBuilder: (_) => [
            const PopupMenuItem(
              value: _MenuAction.clearCompleted,
              child: Text('Erledigte entfernen'),
            ),
            PopupMenuItem(
              value: _MenuAction.deleteAll,
              child: Text(
                'Alle Artikel löschen',
                style: TextStyle(color: colors.error),
              ),
            ),
          ],
        ),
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
                  'Die Einkaufsliste konnte nicht geladen werden. Bitte '
                  'versuche es noch einmal.',
              onRetry: retry,
            ),
          )
        else
          SliverList.list(children: _content()),
      ],
    );
  }

  List<Widget> _content() {
    final open = _items
        .where((item) => !item.completed || _settling.containsKey(item.id))
        .toList();
    final done = _items
        .where((item) => item.completed && !_settling.containsKey(item.id))
        .toList();

    return [
      _InputCard(controller: _input, focusNode: _inputFocus, onSubmit: _submit),
      if (open.isEmpty && _missingStaples.isEmpty && done.isEmpty)
        const EmptyState(
          icon: Icons.shopping_cart_rounded,
          title: 'Alles erledigt',
          text: 'Füge oben Artikel hinzu, z. B. „2 l Milch“.',
        ),
      for (final department in Department.values)
        if (open.any((item) => item.department == department)) ...[
          GroupSectionTitle(title: department.label),
          SurfaceGroup(
            dividerIndent: 60,
            children: [
              for (final item in open.where(
                (item) => item.department == department,
              ))
                _row(item),
            ],
          ),
        ],
      if (_missingStaples.isNotEmpty) ...[
        const GroupSectionTitle(title: 'Immer im Haus – fehlt'),
        SurfaceGroup(
          dividerIndent: 16,
          children: [
            for (final item in _missingStaples)
              GroupRow(
                title: item.name,
                showChevron: false,
                minHeight: 52,
                semanticLabel: '${item.name}, Immer im Haus, fehlt',
                trailing: FilledButton(
                  style: tonalButtonStyle(context),
                  onPressed: () => _addStaple(item),
                  child: Text(
                    'Hinzufügen',
                    semanticsLabel: '${item.name} hinzufügen',
                  ),
                ),
              ),
          ],
        ),
      ],
      if (done.isNotEmpty) ...[
        GroupSectionTitle(
          title: 'Erledigt (${done.length})',
          trailing: IconButton(
            tooltip: _showCompleted
                ? 'Erledigte einklappen'
                : 'Erledigte zeigen',
            onPressed: () => setState(() => _showCompleted = !_showCompleted),
            icon: Icon(
              _showCompleted
                  ? Icons.expand_less_rounded
                  : Icons.expand_more_rounded,
            ),
          ),
        ),
        if (_showCompleted)
          SurfaceGroup(
            dividerIndent: 60,
            children: [for (final item in done) _row(item)],
          ),
      ],
    ];
  }

  Widget _row(ShoppingItem item) {
    return SwipeRow(
      key: ValueKey('shopping-${item.id}'),
      onDelete: () => _delete(item),
      child: _ShoppingRow(
        item: item,
        onToggle: () => _toggle(item),
        onLongPress: () => _itemActions(item),
        actions: {
          const CustomSemanticsAction(label: 'Bearbeiten'): () =>
              showShoppingItemEditor(
                context,
                storage: stores.shopping,
                item: item,
              ),
          const CustomSemanticsAction(label: 'Abteilung ändern'): () =>
              _changeDepartment(item),
          const CustomSemanticsAction(label: 'Löschen'): () => _delete(item),
        },
      ),
    );
  }
}

/// Eingabe-Karte „Artikel hinzufügen“: Eingabetaste fügt hinzu und behält
/// den Fokus.
class _InputCard extends StatelessWidget {
  const _InputCard({
    required this.controller,
    required this.focusNode,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      constraints: const BoxConstraints(minHeight: 52),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(FoodLogRadius.pill),
        boxShadow: colors.shadowCard,
      ),
      padding: const EdgeInsets.only(left: 20, right: 4),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) => onSubmit(),
              onTapOutside: (_) => focusNode.unfocus(),
              style: Theme.of(context).textTheme.bodyLarge,
              decoration: const InputDecoration(
                hintText: 'Artikel hinzufügen',
                contentPadding: EdgeInsets.symmetric(vertical: 14),
                isCollapsed: true,
              ),
            ),
          ),
          ListenableBuilder(
            listenable: controller,
            builder: (context, _) => controller.text.trim().isEmpty
                ? const SizedBox(width: 12)
                : IconButton(
                    tooltip: 'Hinzufügen',
                    onPressed: onSubmit,
                    icon: Icon(Icons.add_circle_rounded, color: colors.primary),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Einkaufszeile: ein Element für VoiceOver (Name, Menge, erledigt).
class _ShoppingRow extends StatelessWidget {
  const _ShoppingRow({
    required this.item,
    required this.onToggle,
    required this.onLongPress,
    required this.actions,
  });

  final ShoppingItem item;
  final VoidCallback onToggle;
  final VoidCallback onLongPress;
  final Map<CustomSemanticsAction, VoidCallback> actions;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);
    final quantity = Quantities.formatStored(item.quantity, item.unit);
    final done = item.completed;

    return Semantics(
      checked: done,
      label: quantity.isEmpty ? item.name : '${item.name}, $quantity',
      onTapHint: done ? 'Wieder offen' : 'Abhaken',
      customSemanticsActions: actions,
      excludeSemantics: true,
      child: InkWell(
        onTap: onToggle,
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 16, 4),
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  height: 44,
                  child: Icon(
                    done
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 24,
                    color: done ? colors.primary : colors.inkSecondary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item.name,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: done ? colors.inkSecondary : colors.ink,
                      decoration: done ? TextDecoration.lineThrough : null,
                      decorationColor: colors.inkSecondary,
                    ),
                  ),
                ),
                if (quantity.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Text(
                    quantity,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.inkSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
