import 'package:material_ui/material_ui.dart';

import '../../data/models/shopping_item.dart';
import '../../data/shopping_storage.dart';
import '../../domain/quantity.dart';
import '../../domain/units.dart';

class ShoppingPage extends StatefulWidget {
  const ShoppingPage({super.key});

  @override
  State<ShoppingPage> createState() => _ShoppingPageState();
}

class _ShoppingPageState extends State<ShoppingPage> {
  final ShoppingStorage _storage = ShoppingStorage();
  List<ShoppingItem> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await _storage.initialize();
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
      if (!mounted) return;
      setState(() {
        _items = items;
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

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Aktion fehlgeschlagen: $error')));
  }

  Future<void> _addItem() async {
    final result = await showModalBottomSheet<_ShoppingDraft>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _ShoppingAddSheet(),
    );
    if (!mounted || result == null) return;
    try {
      _storage.add(
        name: result.name,
        quantity: result.quantity,
        unit: result.unit,
      );
      _reload();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _editItem(ShoppingItem item) async {
    final result = await showModalBottomSheet<_ShoppingDraft>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ShoppingAddSheet(existing: item),
    );
    if (!mounted || result == null) return;
    try {
      _storage.update(
        item.id,
        name: result.name,
        quantity: result.quantity,
        unit: result.unit,
      );
      _reload();
    } catch (e) {
      _showError(e);
    }
  }

  void _toggle(ShoppingItem item, bool value) {
    try {
      _storage.setCompleted(item.id, value);
      _reload();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _delete(ShoppingItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Artikel entfernen?'),
        content: Text('„${item.name}“ von der Einkaufsliste löschen?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Entfernen'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      _storage.delete(item.id);
      _reload();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _clearCompleted() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Erledigte Artikel entfernen?'),
        content: const Text('Nur abgehakte Einkaufsartikel werden gelöscht.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Entfernen'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      _storage.deleteCompleted();
      _reload();
    } catch (e) {
      _showError(e);
    }
  }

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

    final remaining = _items.where((item) => !item.completed).length;
    final completed = _items.length - remaining;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addItem,
        icon: const Icon(Icons.add),
        label: const Text('Artikel'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 105),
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
              if (completed > 0)
                IconButton(
                  tooltip: 'Erledigte entfernen',
                  onPressed: _clearCompleted,
                  icon: const Icon(Icons.delete_sweep_outlined),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$remaining offen · $completed erledigt',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          const Text(
            'Aufgebrauchte Lebensmittel kannst du im Vorrat auf diese Liste setzen.',
          ),
          const SizedBox(height: 20),
          if (_items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Column(
                children: [
                  Icon(
                    Icons.shopping_basket_outlined,
                    size: 64,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 15),
                  Text(
                    'Noch nichts auf deiner Einkaufsliste',
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Füge einen Artikel hinzu oder verbrauche ein Lebensmittel im Vorrat.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _addItem,
                    icon: const Icon(Icons.add),
                    label: const Text('Artikel hinzufügen'),
                  ),
                ],
              ),
            )
          else
            ..._items.map(
              (item) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Checkbox(
                      value: item.completed,
                      onChanged: (value) => _toggle(item, value ?? false),
                      semanticLabel: '${item.name} als erledigt markieren',
                    ),
                    Expanded(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          item.name,
                          style: TextStyle(
                            decoration: item.completed
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        subtitle: Text(
                          '${Quantities.formatNumber(item.quantity)} ${item.unit}',
                        ),
                        onTap: () => _toggle(item, !item.completed),
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Artikelaktionen',
                      onSelected: (value) {
                        if (value == 'edit') {
                          _editItem(item);
                        }
                        if (value == 'delete') {
                          _delete(item);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
                        PopupMenuItem(value: 'delete', child: Text('Löschen')),
                      ],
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

class _ShoppingDraft {
  const _ShoppingDraft(this.name, this.quantity, this.unit);
  final String name;
  final double quantity;
  final String unit;
}

class _ShoppingAddSheet extends StatefulWidget {
  const _ShoppingAddSheet({this.existing});

  final ShoppingItem? existing;

  @override
  State<_ShoppingAddSheet> createState() => _ShoppingAddSheetState();
}

class _ShoppingAddSheetState extends State<_ShoppingAddSheet> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _quantity;
  late String _unit;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _name = TextEditingController(text: existing?.name ?? '');
    _quantity = TextEditingController(
      text: existing == null ? '1' : Quantities.formatNumber(existing.quantity),
    );
    _unit = Units.selectionFor(existing?.unit);
  }

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    super.dispose();
  }

  void _save() {
    if (!_key.currentState!.validate()) return;
    Navigator.of(context).pop(
      _ShoppingDraft(
        _name.text.trim(),
        double.parse(_quantity.text.trim().replaceAll(',', '.')),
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
              widget.existing == null
                  ? 'Einkaufsartikel'
                  : 'Artikel bearbeiten',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Lebensmittel *'),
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
                    decoration: const InputDecoration(labelText: 'Menge *'),
                    validator: (value) {
                      final amount = double.tryParse(
                        (value ?? '').replaceAll(',', '.'),
                      );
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
                      if (value != null) {
                        setState(() => _unit = value);
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.add),
              label: Text(
                widget.existing == null ? 'Zur Einkaufsliste' : 'Speichern',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
