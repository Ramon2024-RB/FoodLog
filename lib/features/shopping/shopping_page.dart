import 'package:material_ui/material_ui.dart';

import '../../data/models/pantry_item.dart';
import '../../data/models/shopping_item.dart';
import '../../data/pantry_storage.dart';
import '../../data/shopping_storage.dart';
import '../../domain/departments.dart';
import '../../domain/ingredient_names.dart';
import '../../domain/quantity.dart';
import '../../domain/shelf_life.dart';
import '../../domain/units.dart';

/// Zerlegt eine Eingabe wie „2 l Milch“ in Name, Menge und Einheit.
/// Ohne Zahl wird der Artikel ohne Mengenangabe übernommen.
({String name, double quantity, String unit}) parseShoppingInput(String text) {
  final line = Quantities.parseLine(text);
  final amount = line.amount;
  if (amount == null || line.name.trim().isEmpty) {
    return (name: text.trim(), quantity: 0, unit: Units.piece);
  }
  return (
    name: line.name.trim(),
    quantity: amount.maximum,
    unit: line.unit ?? Units.piece,
  );
}

class ShoppingPage extends StatefulWidget {
  const ShoppingPage({super.key});

  @override
  State<ShoppingPage> createState() => _ShoppingPageState();
}

class _ShoppingPageState extends State<ShoppingPage> {
  final ShoppingStorage _storage = ShoppingStorage();
  final PantryStorage _pantry = PantryStorage();
  final TextEditingController _input = TextEditingController();
  final FocusNode _inputFocus = FocusNode();
  List<ShoppingItem> _items = [];
  List<PantryItem> _missingStaples = [];
  bool _loading = true;
  bool _showCompleted = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void dispose() {
    _input.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      await _storage.initialize();
      await _pantry.initialize();
      if (!mounted) return;
      _reload();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  void _reload() {
    try {
      final items = _storage.getItems();
      final openKeys = {
        for (final item in items)
          if (!item.completed) IngredientNames.key(item.name),
      };
      // Grundvorrat mit Menge 0, der nicht offen auf der Liste steht.
      final missing = _pantry
          .getItems()
          .where((item) => item.staple && item.quantity <= 0)
          .where((item) => !openKeys.contains(IngredientNames.key(item.name)))
          .toList();
      if (!mounted) return;
      setState(() {
        _items = items;
        _missingStaples = missing;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _run(void Function() action) {
    try {
      action();
      _reload();
    } catch (e) {
      _showMessage('Aktion fehlgeschlagen: $e');
    }
  }

  void _submitInput() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final parsed = parseShoppingInput(text);
    _run(
      () => _storage.add(
        name: parsed.name,
        quantity: parsed.quantity,
        unit: parsed.unit,
      ),
    );
    _input.clear();
    _inputFocus.requestFocus();
  }

  Future<void> _editItem(ShoppingItem item) async {
    final result = await showModalBottomSheet<_ShoppingDraft>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ShoppingEditSheet(existing: item),
    );
    if (!mounted || result == null) return;
    _run(
      () => _storage.update(
        item.id,
        name: result.name,
        quantity: result.quantity,
        unit: result.unit,
      ),
    );
  }

  Future<void> _changeDepartment(ShoppingItem item) async {
    final department = await showDialog<Department>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Abteilung ändern'),
        children: [
          for (final department in Department.values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, department),
              child: Row(
                children: [
                  Expanded(child: Text(department.label)),
                  if (department == item.department)
                    const Icon(Icons.check, size: 18),
                ],
              ),
            ),
        ],
      ),
    );
    if (department == null || !mounted) return;
    _run(() => _storage.setDepartment(item, department));
  }

  void _toggle(ShoppingItem item, bool value) =>
      _run(() => _storage.setCompleted(item.id, value));

  void _delete(ShoppingItem item) {
    _run(() => _storage.delete(item.id));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${item.name} gelöscht'),
        action: SnackBarAction(
          label: 'Rückgängig',
          onPressed: () => _run(
            () => _storage.add(
              name: item.name,
              quantity: item.quantity,
              unit: item.unit,
              department: item.department,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _clearCompleted() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.kitchen_outlined),
              title: const Text('In den Vorrat übernehmen'),
              onTap: () => Navigator.pop(sheetContext, 'pantry'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_sweep_outlined),
              title: const Text('Nur entfernen'),
              onTap: () => Navigator.pop(sheetContext, 'remove'),
            ),
            ListTile(
              leading: const Icon(Icons.close),
              title: const Text('Abbrechen'),
              onTap: () => Navigator.pop(sheetContext),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'remove') {
      _run(_storage.deleteCompleted);
    } else if (choice == 'pantry') {
      await _transferToPantry();
    }
  }

  // Frische Ware fragt nach einem Datum; alles andere wird ohne Datum
  // übernommen.
  Future<void> _transferToPantry() async {
    final fresh = _items
        .where((item) => item.completed && item.department.isFresh)
        .toList();
    var dates = <String, PurchaseDate>{};
    if (fresh.isNotEmpty) {
      final chosen = await showModalBottomSheet<Map<String, PurchaseDate>>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => _PurchaseDatesSheet(items: fresh),
      );
      if (chosen == null || !mounted) return;
      dates = chosen;
    }
    try {
      final count = _storage.transferCompletedToPantry(dates: dates);
      _reload();
      _showMessage('$count Artikel in den Vorrat übernommen');
    } catch (e) {
      _showMessage('Übernahme fehlgeschlagen: $e');
    }
  }

  Future<void> _deleteAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Alle Artikel löschen?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Alle löschen'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) _run(_storage.deleteAll);
  }

  void _addStaple(PantryItem item) => _run(
    () => _storage.add(
      name: item.name,
      quantity: item.effectiveRestockQuantity,
      unit: item.unit,
      department: item.department,
    ),
  );

  Widget _itemTile(ShoppingItem item) {
    final theme = Theme.of(context);
    final quantity = Quantities.formatStored(item.quantity, item.unit);
    return Semantics(
      label:
          '${item.name}${quantity.isEmpty ? '' : ', $quantity'}, '
          '${item.completed ? 'erledigt' : 'nicht erledigt'}',
      excludeSemantics: true,
      child: ListTile(
        leading: IconButton(
          tooltip: item.completed ? 'Wieder offen' : 'Abhaken',
          onPressed: () => _toggle(item, !item.completed),
          icon: Icon(
            item.completed ? Icons.check_circle : Icons.radio_button_unchecked,
            color: item.completed ? theme.colorScheme.primary : null,
          ),
        ),
        title: Text(
          item.name,
          style: TextStyle(
            decoration: item.completed ? TextDecoration.lineThrough : null,
            color: item.completed ? theme.disabledColor : null,
          ),
        ),
        subtitle: quantity.isEmpty ? null : Text(quantity),
        onTap: () => _toggle(item, !item.completed),
        trailing: PopupMenuButton<String>(
          tooltip: 'Artikelaktionen',
          onSelected: (value) {
            switch (value) {
              case 'edit':
                _editItem(item);
              case 'department':
                _changeDepartment(item);
              case 'delete':
                _delete(item);
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
            PopupMenuItem(value: 'department', child: Text('Abteilung ändern')),
            PopupMenuItem(value: 'delete', child: Text('Löschen')),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 6),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Einkaufsliste konnte nicht geladen werden.'),
              const SizedBox(height: 10),
              SelectableText(_error!),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _initialize,
                child: const Text('Erneut versuchen'),
              ),
            ],
          ),
        ),
      );
    }

    final open = _items.where((item) => !item.completed).toList();
    final completed = _items.where((item) => item.completed).toList();
    final byDepartment = <Department, List<ShoppingItem>>{};
    for (final item in open) {
      (byDepartment[item.department] ??= []).add(item);
    }
    for (final list in byDepartment.values) {
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Einkauf',
                style: Theme.of(context).textTheme.headlineLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Weitere Aktionen',
              onSelected: (value) {
                if (value == 'clear') _clearCompleted();
                if (value == 'all') _deleteAll();
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'clear',
                  enabled: completed.isNotEmpty,
                  child: const Text('Erledigte entfernen'),
                ),
                PopupMenuItem(
                  value: 'all',
                  enabled: _items.isNotEmpty,
                  child: const Text('Alle Artikel löschen'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _input,
          focusNode: _inputFocus,
          textInputAction: TextInputAction.done,
          textCapitalization: TextCapitalization.sentences,
          onSubmitted: (_) => _submitInput(),
          decoration: InputDecoration(
            hintText: 'Artikel hinzufügen, z. B. „2 l Milch“',
            prefixIcon: const Icon(Icons.add),
            suffixIcon: IconButton(
              tooltip: 'Hinzufügen',
              onPressed: _submitInput,
              icon: const Icon(Icons.send),
            ),
          ),
        ),
        if (_items.isEmpty && _missingStaples.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Column(
              children: [
                Icon(
                  Icons.shopping_cart_outlined,
                  size: 48,
                  color: Theme.of(context).disabledColor,
                ),
                const SizedBox(height: 12),
                Text(
                  'Alles erledigt',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                const Text('Füge Artikel hinzu.'),
              ],
            ),
          ),
        for (final department in Department.values)
          if (byDepartment[department] case final items?) ...[
            _sectionTitle(department.label),
            Card(
              margin: EdgeInsets.zero,
              child: Column(children: [for (final i in items) _itemTile(i)]),
            ),
          ],
        if (_missingStaples.isNotEmpty) ...[
          _sectionTitle('Immer im Haus – fehlt'),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                for (final item in _missingStaples)
                  ListTile(
                    title: Text(item.name),
                    subtitle: Text(
                      Quantities.formatStored(
                        item.effectiveRestockQuantity,
                        item.unit,
                      ),
                    ),
                    trailing: TextButton.icon(
                      onPressed: () => _addStaple(item),
                      icon: const Icon(Icons.add_circle_outline),
                      label: const Text('Hinzufügen'),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (completed.isNotEmpty) ...[
          InkWell(
            onTap: () => setState(() => _showCompleted = !_showCompleted),
            child: Row(
              children: [
                Expanded(
                  child: _sectionTitle('Erledigt (${completed.length})'),
                ),
                Icon(_showCompleted ? Icons.expand_less : Icons.expand_more),
              ],
            ),
          ),
          if (_showCompleted) ...[
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                children: [for (final i in completed) _itemTile(i)],
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _transferToPantry,
              icon: const Icon(Icons.kitchen_outlined),
              label: const Text('Gekauftes in den Vorrat übernehmen'),
            ),
          ],
        ],
      ],
    );
  }
}

class _ShoppingDraft {
  const _ShoppingDraft(this.name, this.quantity, this.unit);
  final String name;
  final double quantity;
  final String unit;
}

class _ShoppingEditSheet extends StatefulWidget {
  const _ShoppingEditSheet({required this.existing});

  final ShoppingItem existing;

  @override
  State<_ShoppingEditSheet> createState() => _ShoppingEditSheetState();
}

class _ShoppingEditSheetState extends State<_ShoppingEditSheet> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _quantity;
  late String _unit;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _name = TextEditingController(text: existing.name);
    _quantity = TextEditingController(
      text: existing.hasQuantity
          ? Quantities.formatNumber(existing.quantity)
          : '',
    );
    _unit = Units.selectionFor(existing.unit);
  }

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    super.dispose();
  }

  void _save() {
    if (!_key.currentState!.validate()) return;
    final text = _quantity.text.trim();
    Navigator.of(context).pop(
      _ShoppingDraft(
        _name.text.trim(),
        text.isEmpty ? 0 : double.parse(text.replaceAll(',', '.')),
        _unit,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Form(
        key: _key,
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(
              'Artikel bearbeiten',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Name *'),
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? 'Bitte Namen eingeben' : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _quantity,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Menge',
                      hintText: 'ohne Angabe',
                    ),
                    validator: (value) {
                      final text = (value ?? '').trim();
                      if (text.isEmpty) return null;
                      final amount = double.tryParse(text.replaceAll(',', '.'));
                      return amount == null || !amount.isFinite || amount <= 0
                          ? 'Menge > 0'
                          : null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _unit,
                    decoration: const InputDecoration(labelText: 'Einheit'),
                    items: Units.choicesFor(_unit)
                        .map(
                          (unit) =>
                              DropdownMenuItem(value: unit, child: Text(unit)),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) setState(() => _unit = value);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check),
              label: const Text('Sichern'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fragt für frische Ware Datumsart und Datum ab, bevor sie in den Vorrat
/// übernommen wird. Ohne Datum wird „Keins“ gespeichert.
class _PurchaseDatesSheet extends StatefulWidget {
  const _PurchaseDatesSheet({required this.items});

  final List<ShoppingItem> items;

  @override
  State<_PurchaseDatesSheet> createState() => _PurchaseDatesSheetState();
}

class _PurchaseDatesSheetState extends State<_PurchaseDatesSheet> {
  late final Map<String, DateKind> _kinds = {
    for (final item in widget.items)
      item.id: item.department.suggestedDateKind == DateKind.none
          ? DateKind.bestBefore
          : item.department.suggestedDateKind,
  };
  final Map<String, DateTime> _dates = {};

  Future<void> _pick(ShoppingItem item) async {
    final now = DateTime.now();
    final result = await showDatePicker(
      context: context,
      initialDate: _dates[item.id] ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10, 12, 31),
      helpText: '${_kinds[item.id]!.label}: ${item.name}',
      cancelText: 'Abbrechen',
      confirmText: 'Übernehmen',
    );
    if (result == null || !mounted) return;
    setState(() => _dates[item.id] = ShelfLife.dateOnly(result));
  }

  String _dateText(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}.'
      '${date.month.toString().padLeft(2, '0')}.${date.year}';

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Text(
              'Haltbarkeit eintragen',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('Für frische Ware. Ohne Datum wird keins gespeichert.'),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final item in widget.items)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            SegmentedButton<DateKind>(
                              segments: const [
                                ButtonSegment(
                                  value: DateKind.useBy,
                                  label: Text('Verbr.'),
                                ),
                                ButtonSegment(
                                  value: DateKind.bestBefore,
                                  label: Text('MHD'),
                                ),
                              ],
                              selected: {_kinds[item.id]!},
                              onSelectionChanged: (value) =>
                                  setState(() => _kinds[item.id] = value.first),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _pick(item),
                                child: Text(
                                  _dates[item.id] == null
                                      ? 'Datum'
                                      : _dateText(_dates[item.id]!),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, {
                    for (final item in widget.items)
                      if (_dates[item.id] != null)
                        item.id: PurchaseDate(
                          _kinds[item.id]!,
                          _dates[item.id],
                        ),
                  }),
                  child: const Text('In den Vorrat übernehmen'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
