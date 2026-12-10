import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../data/models/pantry_item.dart';
import '../../data/pantry_storage.dart';
import '../../data/shopping_storage.dart';
import '../../domain/departments.dart';
import '../../domain/quantity.dart';
import '../../domain/shelf_life.dart';
import '../../domain/units.dart';

const _locations = <String>[
  'Kühlschrank',
  'Gefrierschrank',
  'Vorratsschrank',
  'Sonstiges',
];

DateTime _dateOnly(DateTime date) => ShelfLife.dateOnly(date);

String _displayDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}.'
    '${date.month.toString().padLeft(2, '0')}.${date.year}';

double _quantityStep(String unit) {
  switch (unit) {
    case Units.gram:
    case Units.milliliter:
      return 50;
    case Units.kilogram:
    case Units.liter:
      return 0.1;
    default:
      return 1;
  }
}

IconData _departmentIcon(Department department) {
  switch (department) {
    case Department.produce:
      return Icons.eco_outlined;
    case Department.bakery:
      return Icons.bakery_dining_outlined;
    case Department.chilled:
      return Icons.egg_outlined;
    case Department.meatFish:
      return Icons.set_meal_outlined;
    case Department.frozen:
      return Icons.ac_unit_outlined;
    case Department.pantry:
      return Icons.inventory_2_outlined;
    case Department.spicesBaking:
      return Icons.spa_outlined;
    case Department.drinks:
      return Icons.local_drink_outlined;
    case Department.household:
      return Icons.cleaning_services_outlined;
    case Department.other:
      return Icons.kitchen_outlined;
  }
}

enum _PantrySort { recentlyUpdated, name, expiry }

class PantryPage extends StatefulWidget {
  const PantryPage({super.key});

  @override
  State<PantryPage> createState() => _PantryPageState();
}

class _PantryPageState extends State<PantryPage> {
  final PantryStorage _storage = PantryStorage();
  final ShoppingStorage _shopping = ShoppingStorage();
  final TextEditingController _searchController = TextEditingController();
  final Uuid _uuid = const Uuid();

  List<PantryItem> _items = [];
  bool _loading = true;
  String? _error;
  String _search = '';
  Department? _selectedDepartment;
  String? _selectedLocation;
  _PantrySort _sort = _PantrySort.recentlyUpdated;
  bool _onlyUrgent = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await _storage.initialize();
      await _shopping.initialize();
      if (!mounted) return;
      _reload();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  void _reload() {
    try {
      final data = _storage.getItems();
      if (!mounted) return;
      setState(() {
        _items = data;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openEditor([PantryItem? existing]) async {
    final item = await showModalBottomSheet<PantryItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _PantryEditorSheet(
        existing: existing,
        idGenerator: _uuid,
        suggestDepartment: _shopping.suggestDepartment,
      ),
    );
    if (!mounted || item == null) return;
    try {
      _storage.save(item);
      _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? '${item.name} zum Vorrat hinzugefügt'
                : '${item.name} aktualisiert',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Speichern fehlgeschlagen: $error')),
      );
    }
  }

  void _showActionError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Aktion fehlgeschlagen: $error')));
  }

  Future<void> _quickAdd() async {
    final item = await showModalBottomSheet<PantryItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _QuickPantrySheet(
        idGenerator: _uuid,
        suggestDepartment: _shopping.suggestDepartment,
      ),
    );
    if (item == null || !mounted) return;
    try {
      _storage.save(item);
      _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${item.name} zum Vorrat hinzugefügt')),
      );
    } catch (error) {
      _showActionError(error);
    }
  }

  void _increase(PantryItem item) {
    try {
      _storage.save(
        item.withQuantity(
          PantryStorage.roundQuantity(item.quantity + _quantityStep(item.unit)),
        ),
      );
      _reload();
    } catch (error) {
      _showActionError(error);
    }
  }

  Future<void> _consumeAmount(PantryItem item, double amount) async {
    if (!amount.isFinite || amount <= 0) return;
    var addShopping = false;
    // Grundvorrat kommt beim Aufbrauchen automatisch auf die Liste; bei
    // anderen Artikeln wird gefragt.
    if (amount >= item.quantity && !item.staple) {
      final choice = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Lebensmittel aufgebraucht'),
          content: Text(
            '„${item.name}“ wird aus dem Vorrat entfernt. Auf die '
            'Einkaufsliste setzen '
            '(${Quantities.formatStored(item.effectiveRestockQuantity, item.unit)})?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Abbrechen'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Nur aufbrauchen'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Zum Einkauf'),
            ),
          ],
        ),
      );
      if (!mounted || choice == null) return;
      addShopping = choice;
    }
    try {
      final result = _storage.consume(
        item,
        amount,
        toShoppingList: addShopping,
      );
      _reload();
      if (!mounted) return;
      final onList = addShopping || result.staplesToShopping.isNotEmpty;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            onList
                ? '${item.name} auf die Einkaufsliste gesetzt'
                : '${item.name}: Verbrauch gespeichert',
          ),
        ),
      );
    } catch (error) {
      _showActionError(error);
    }
  }

  Future<void> _openConsumeSheet(PantryItem item) async {
    final amount = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _ConsumePantrySheet(item: item),
    );
    if (!mounted || amount == null) return;
    await _consumeAmount(item, amount);
  }

  Future<void> _deleteItem(PantryItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Lebensmittel entfernen?'),
        content: Text('„${item.name}“ aus deinem Vorrat löschen?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Entfernen'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      _storage.delete(item.id);
      _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('${item.name} entfernt')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Löschen fehlgeschlagen: $error')));
    }
  }

  List<PantryItem> get _visibleItems {
    final query = _search.toLowerCase().trim();
    final visible = _items.where((item) {
      if (_onlyUrgent) {
        final info = ShelfLife.of(item, DateTime.now());
        if (!info.isDueSoon && !info.isExpired) return false;
      }
      if (_selectedDepartment != null &&
          item.department != _selectedDepartment) {
        return false;
      }
      if (_selectedLocation != null && item.location != _selectedLocation) {
        return false;
      }
      if (query.isEmpty) return true;
      return item.name.toLowerCase().contains(query) ||
          item.department.label.toLowerCase().contains(query) ||
          item.location.toLowerCase().contains(query) ||
          item.note.toLowerCase().contains(query);
    }).toList();

    switch (_sort) {
      case _PantrySort.recentlyUpdated:
        visible.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      case _PantrySort.name:
        visible.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      case _PantrySort.expiry:
        visible.sort(ShelfLife.consumeOrder);
    }
    return visible;
  }

  int get _expiredCount => ShelfLife.expiredCount(_items, DateTime.now());

  int get _unsafeCount =>
      _items.where((item) => ShelfLife.isUnsafe(item, DateTime.now())).length;

  /// „Läuft bald ab“ ohne bereits Abgelaufenes.
  int get _dueSoonCount => ShelfLife.dueSoonCount(_items, DateTime.now());

  Widget _statCard({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 10),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }

  Widget _filters() {
    final hasFilters =
        _selectedDepartment != null ||
        _selectedLocation != null ||
        _search.isNotEmpty ||
        _onlyUrgent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _searchController,
          onChanged: (value) => setState(() => _search = value),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Lebensmittel suchen ...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _search.isNotEmpty
                ? IconButton(
                    tooltip: 'Suche löschen',
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _search = '');
                    },
                  )
                : null,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                key: ValueKey('department-${_selectedDepartment?.name}'),
                initialValue: _selectedDepartment?.name ?? '',
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Abteilung',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
                items: [
                  const DropdownMenuItem(value: '', child: Text('Alle')),
                  ...Department.values.map(
                    (department) => DropdownMenuItem(
                      value: department.name,
                      child: Text(
                        department.label,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: (value) => setState(() {
                  _selectedDepartment = value == null || value.isEmpty
                      ? null
                      : Department.fromKey(value);
                }),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String>(
                key: ValueKey('location-${_selectedLocation ?? 'all'}'),
                initialValue: _selectedLocation ?? '',
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Lagerort',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
                items: [
                  const DropdownMenuItem(value: '', child: Text('Alle')),
                  ..._locations.map(
                    (location) => DropdownMenuItem(
                      value: location,
                      child: Text(location, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
                onChanged: (value) => setState(() {
                  _selectedLocation = value == null || value.isEmpty
                      ? null
                      : value;
                }),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                '${_visibleItems.length} von ${_items.length} Lebensmitteln',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            if (hasFilters)
              TextButton(
                onPressed: () {
                  _searchController.clear();
                  setState(() {
                    _search = '';
                    _selectedDepartment = null;
                    _selectedLocation = null;
                    _onlyUrgent = false;
                  });
                },
                child: const Text('Zurücksetzen'),
              ),
            PopupMenuButton<_PantrySort>(
              tooltip: 'Sortierung',
              initialValue: _sort,
              onSelected: (sort) => setState(() => _sort = sort),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: _PantrySort.recentlyUpdated,
                  child: Text('Zuletzt bearbeitet'),
                ),
                PopupMenuItem(value: _PantrySort.name, child: Text('Name A–Z')),
                PopupMenuItem(
                  value: _PantrySort.expiry,
                  child: Text('Ablauf zuerst'),
                ),
              ],
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.sort, size: 20),
                    SizedBox(width: 5),
                    Text('Sortieren'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _itemCard(PantryItem item) {
    final theme = Theme.of(context);
    final info = ShelfLife.of(item, DateTime.now());
    final warning = const Color(0xFFC93400);
    final (String? dateInfo, Color? dateColor) = switch (info.level) {
      ExpiryLevel.useByExpired => (
        'Verbrauchsdatum überschritten – nicht mehr verzehren',
        theme.colorScheme.error,
      ),
      ExpiryLevel.useBySoon => (
        info.daysLeft == 0
            ? 'Heute verbrauchen'
            : info.daysLeft == 1
            ? 'Morgen verbrauchen'
            : 'Verbr. bis ${_displayDate(item.expiryDate!)}',
        theme.colorScheme.error,
      ),
      ExpiryLevel.bestBeforeExpired => (
        'MHD abgelaufen – oft noch gut, bitte prüfen',
        warning,
      ),
      ExpiryLevel.bestBeforeSoon => (
        info.daysLeft == 0 ? 'MHD heute' : 'MHD in ${info.daysLeft} T.',
        warning,
      ),
      ExpiryLevel.ok => (
        '${item.dateKind == DateKind.useBy ? 'Verbr.' : 'MHD'} '
            '${_displayDate(item.expiryDate!)}',
        theme.colorScheme.onSurfaceVariant,
      ),
      ExpiryLevel.none => (null, null),
    };
    final urgent =
        info.level != ExpiryLevel.ok && info.level != ExpiryLevel.none;
    final quantityText = item.staple && item.quantity <= 0
        ? 'Immer im Haus – aufgebraucht'
        : '${Quantities.formatNumber(item.quantity)} ${item.unit} vorhanden';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: info.level == ExpiryLevel.useByExpired
          ? theme.colorScheme.errorContainer
          : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openEditor(item),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 6, 13),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer.withValues(
                        alpha: 0.55,
                      ),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(
                      _departmentIcon(item.department),
                      color: theme.colorScheme.primary,
                      size: 25,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (item.staple)
                              Padding(
                                padding: const EdgeInsets.only(right: 4),
                                child: Icon(
                                  Icons.push_pin,
                                  size: 14,
                                  semanticLabel: 'Immer im Haus',
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            Expanded(
                              child: Text(
                                item.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${item.location} · ${item.department.label}',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          quantityText,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (dateInfo != null) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(
                                info.level == ExpiryLevel.useByExpired
                                    ? Icons.dangerous_outlined
                                    : Icons.event_outlined,
                                size: 15,
                                color: dateColor,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  dateInfo,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: dateColor,
                                    fontWeight: urgent
                                        ? FontWeight.w700
                                        : FontWeight.normal,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Aktionen für ${item.name}',
                    onSelected: (action) {
                      if (action == 'edit') {
                        _openEditor(item);
                      } else if (action == 'delete') {
                        _deleteItem(item);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'edit',
                        child: ListTile(
                          dense: true,
                          leading: Icon(Icons.edit_outlined),
                          title: Text('Bearbeiten'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: ListTile(
                          dense: true,
                          leading: Icon(Icons.delete_outline),
                          title: Text('Entfernen'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const Divider(height: 18),
              Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [
                  Text(
                    'Schritt: ${Quantities.formatNumber(_quantityStep(item.unit))} ${item.unit}',
                    style: theme.textTheme.bodySmall,
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Menge verringern',
                    onPressed: () =>
                        _consumeAmount(item, _quantityStep(item.unit)),
                    icon: const Icon(Icons.remove),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Menge erhöhen',
                    onPressed: () => _increase(item),
                    icon: const Icon(Icons.add),
                  ),
                  TextButton(
                    onPressed: () => _openConsumeSheet(item),
                    child: const Text('Verbrauchen'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 40),
              const SizedBox(height: 12),
              const Text('Der Vorrat konnte nicht geladen werden.'),
              const SizedBox(height: 8),
              SelectableText(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  setState(() {
                    _loading = true;
                    _error = null;
                  });
                  _initialize();
                },
                child: const Text('Erneut versuchen'),
              ),
            ],
          ),
        ),
      );
    }

    final visible = _visibleItems;
    final hasAny = _items.isNotEmpty;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.add),
        label: const Text('Lebensmittel'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 110),
        children: [
          Text(
            'Mein Vorrat',
            style: Theme.of(context).textTheme.headlineLarge
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            'Alles im Blick, was du zu Hause hast.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 14),
          FilledButton.tonalIcon(
            onPressed: _quickAdd,
            icon: const Icon(Icons.bolt_outlined),
            label: const Text('Schnellerfassung'),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _statCard(
                icon: Icons.inventory_2_outlined,
                value: '${_items.length}',
                label: 'Lebensmittel',
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 10),
              _statCard(
                icon: Icons.event_outlined,
                value: '$_dueSoonCount',
                label: 'Läuft bald ab',
                color: const Color(0xFFB66A12),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_unsafeCount > 0)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: ListTile(
                leading: const Icon(Icons.dangerous_outlined),
                title: Text(
                  '$_unsafeCount Lebensmittel mit überschrittenem '
                  'Verbrauchsdatum',
                ),
                subtitle: const Text('Nicht mehr verzehren.'),
              ),
            ),
          if (_expiredCount > _unsafeCount)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                '${_expiredCount - _unsafeCount} Lebensmittel mit '
                'überschrittenem MHD. Oft noch gut – Aussehen, Geruch und '
                'Geschmack prüfen.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          if (hasAny)
            Align(
              alignment: Alignment.centerLeft,
              child: FilterChip(
                label: Text(
                  'Abgelaufen oder bald fällig '
                  '(${_dueSoonCount + _expiredCount})',
                ),
                avatar: const Icon(Icons.event_outlined, size: 18),
                selected: _onlyUrgent,
                onSelected: (value) => setState(() => _onlyUrgent = value),
              ),
            ),
          const SizedBox(height: 10),
          if (hasAny) ...[
            _filters(),
            const SizedBox(height: 12),
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Column(
                  children: [
                    Icon(
                      Icons.search_off_outlined,
                      size: 56,
                      color: Theme.of(context).colorScheme.outline,
                    ),
                    const SizedBox(height: 12),
                    const Text('Keine passenden Lebensmittel gefunden.'),
                  ],
                ),
              )
            else
              ...visible.map(_itemCard),
          ] else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 45),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.kitchen_outlined,
                      size: 58,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Dein Vorrat ist noch leer',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Füge dein erstes Lebensmittel hinzu. Menge, Lagerort und MHD kannst du jederzeit ändern.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: () => _openEditor(),
                    icon: const Icon(Icons.add),
                    label: const Text('Erstes Lebensmittel hinzufügen'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Wandelt eine Mengeneingabe mit Komma oder Punkt um.
double? _parseQuantity(String? text) =>
    double.tryParse((text ?? '').trim().replaceAll(',', '.'));

class _PantryEditorSheet extends StatefulWidget {
  const _PantryEditorSheet({
    required this.existing,
    required this.idGenerator,
    required this.suggestDepartment,
  });

  final PantryItem? existing;
  final Uuid idGenerator;

  /// Abteilungsvorschlag für einen Namen (gemerkt, Vorrat, Stichwort).
  final Department Function(String name) suggestDepartment;

  @override
  State<_PantryEditorSheet> createState() => _PantryEditorSheetState();
}

class _PantryEditorSheetState extends State<_PantryEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _quantityController;
  late final TextEditingController _restockController;
  late final TextEditingController _noteController;
  late String _unit;
  late Department _department;
  late String _location;
  late DateKind _dateKind;
  late bool _staple;
  DateTime? _date;

  // Bei neuen Artikeln folgt die Abteilung dem Namen, bis sie von Hand
  // gewählt wurde.
  bool _departmentChosen = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _quantityController = TextEditingController(
      text: existing == null ? '1' : Quantities.formatNumber(existing.quantity),
    );
    _restockController = TextEditingController(
      text: existing == null
          ? ''
          : Quantities.formatNumber(existing.effectiveRestockQuantity),
    );
    _noteController = TextEditingController(text: existing?.note ?? '');
    _unit = Units.selectionFor(existing?.unit);
    _department = existing?.department ?? Department.other;
    _departmentChosen = existing != null;
    _location = _locations.contains(existing?.location)
        ? existing!.location
        : 'Vorratsschrank';
    _dateKind = existing?.dateKind ?? DateKind.bestBefore;
    _date = existing?.expiryDate;
    _staple = existing?.staple ?? false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();
    _restockController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _nameChanged(String name) {
    if (_departmentChosen) return;
    setState(() => _department = widget.suggestDepartment(name));
  }

  Future<void> _chooseDate() async {
    final now = DateTime.now();
    final result = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 30, 12, 31),
      helpText: _dateKind.label,
      cancelText: 'Abbrechen',
      confirmText: 'Übernehmen',
    );
    if (!mounted || result == null) return;
    setState(() => _date = _dateOnly(result));
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final now = DateTime.now();
    final existing = widget.existing;
    final quantity = _parseQuantity(_quantityController.text)!;
    final restock = _parseQuantity(_restockController.text);
    final item = PantryItem(
      id: existing?.id ?? widget.idGenerator.v4(),
      name: _nameController.text.trim(),
      quantity: quantity,
      unit: _unit,
      department: _department,
      location: _location,
      note: _noteController.text.trim(),
      dateKind: _dateKind,
      expiryDate: _dateKind == DateKind.none ? null : _date,
      staple: _staple,
      restockQuantity: restock != null && restock > 0 ? restock : quantity,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    Navigator.of(context).pop(item);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FractionallySizedBox(
      heightFactor: 0.94,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.existing == null
                          ? 'Vorrat hinzufügen'
                          : 'Vorrat bearbeiten',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Schließen',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 100,
                onChanged: _nameChanged,
                decoration: const InputDecoration(
                  labelText: 'Name *',
                  hintText: 'z. B. Milch, Tomaten, Nudeln',
                  prefixIcon: Icon(Icons.restaurant_outlined),
                ),
                validator: (value) => (value ?? '').trim().isEmpty
                    ? 'Bitte einen Namen eingeben'
                    : null,
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: _quantityController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Menge *',
                        hintText: '1,5',
                      ),
                      validator: (value) {
                        final amount = _parseQuantity(value);
                        // Grundvorrat darf mit 0 („aufgebraucht“) stehen.
                        final minimumOk = _staple
                            ? amount != null && amount >= 0
                            : amount != null && amount > 0;
                        if (!minimumOk || !amount.isFinite) {
                          return _staple ? 'Menge ≥ 0' : 'Menge > 0';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<String>(
                      initialValue: _unit,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Einheit'),
                      items: Units.choicesFor(_unit)
                          .map(
                            (unit) => DropdownMenuItem(
                              value: unit,
                              child: Text(
                                unit,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) setState(() => _unit = value);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _restockController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Packungsgröße (Nachkaufmenge)',
                  hintText: 'Standard: erfasste Menge',
                  suffixText: _unit,
                ),
                validator: (value) {
                  if ((value ?? '').trim().isEmpty) return null;
                  final amount = _parseQuantity(value);
                  return amount == null || !amount.isFinite || amount <= 0
                      ? 'Menge > 0'
                      : null;
                },
              ),
              const SizedBox(height: 20),
              Text('Haltbarkeit', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              SegmentedButton<DateKind>(
                segments: [
                  for (final kind in DateKind.values)
                    ButtonSegment(value: kind, label: Text(kind.label)),
                ],
                selected: {_dateKind},
                onSelectionChanged: (value) =>
                    setState(() => _dateKind = value.first),
              ),
              const SizedBox(height: 6),
              if (_dateKind != DateKind.none) ...[
                Text(
                  _dateKind == DateKind.useBy
                      ? 'Für leicht verderbliche Lebensmittel wie Hackfleisch '
                            'oder Fisch. Nach Ablauf nicht mehr essen.'
                      : 'Nach Ablauf oft noch genießbar. Aussehen, Geruch und '
                            'Geschmack prüfen.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _chooseDate,
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(
                    _date == null
                        ? '${_dateKind.label} auswählen'
                        : _displayDate(_date!),
                  ),
                ),
                if (_date != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => setState(() => _date = null),
                      icon: const Icon(Icons.close, size: 18),
                      label: const Text('Datum entfernen'),
                    ),
                  ),
              ],
              const SizedBox(height: 16),
              DropdownButtonFormField<Department>(
                key: ValueKey(_department),
                initialValue: _department,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Abteilung',
                  prefixIcon: Icon(Icons.storefront_outlined),
                ),
                items: Department.values
                    .map(
                      (department) => DropdownMenuItem(
                        value: department,
                        child: Text(department.label),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _department = value;
                    _departmentChosen = true;
                  });
                },
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _location,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Lagerort',
                  prefixIcon: Icon(Icons.kitchen_outlined),
                ),
                items: _locations
                    .map(
                      (location) => DropdownMenuItem(
                        value: location,
                        child: Text(location),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _location = value);
                },
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _staple,
                onChanged: (value) => setState(() => _staple = value),
                title: const Text('Immer im Haus'),
                subtitle: const Text(
                  'Fehlt der Artikel, setzt FoodLog ihn auf die Einkaufsliste.',
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _noteController,
                minLines: 2,
                maxLines: 4,
                maxLength: 300,
                decoration: const InputDecoration(
                  labelText: 'Notiz (optional)',
                  hintText: 'z. B. Angebrochene Packung',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.save_outlined),
                label: Text(
                  widget.existing == null
                      ? 'Zum Vorrat hinzufügen'
                      : 'Änderungen speichern',
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }
}

// Schnellerfassung: Name, Menge, Einheit und Abteilung. Die Abteilung wird
// aus dem Namen vorgeschlagen; Haltbarkeit und Notiz lassen sich später im
// Editor ergänzen.
class _QuickPantrySheet extends StatefulWidget {
  const _QuickPantrySheet({
    required this.idGenerator,
    required this.suggestDepartment,
  });

  final Uuid idGenerator;
  final Department Function(String name) suggestDepartment;

  @override
  State<_QuickPantrySheet> createState() => _QuickPantrySheetState();
}

class _QuickPantrySheetState extends State<_QuickPantrySheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  String _unit = Units.defaultUnit;
  Department _department = Department.other;
  bool _departmentChosen = false;

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final now = DateTime.now();
    final quantity = _parseQuantity(_quantity.text)!;
    Navigator.of(context).pop(
      PantryItem(
        id: widget.idGenerator.v4(),
        name: _name.text.trim(),
        quantity: quantity,
        unit: _unit,
        department: _department,
        location: _department.suggestedLocation,
        note: '',
        dateKind: DateKind.none,
        expiryDate: null,
        staple: false,
        restockQuantity: quantity,
        createdAt: now,
        updatedAt: now,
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
        key: _formKey,
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(
              'Schnell hinzufügen',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text('Haltbarkeit und Notizen kannst du später ergänzen.'),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              autofocus: true,
              maxLength: 100,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (name) {
                if (_departmentChosen) return;
                setState(() => _department = widget.suggestDepartment(name));
              },
              decoration: const InputDecoration(labelText: 'Name *'),
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? 'Bitte Namen eingeben' : null,
            ),
            const SizedBox(height: 8),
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
                      final number = _parseQuantity(value);
                      return number == null || !number.isFinite || number <= 0
                          ? 'Menge > 0'
                          : null;
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _unit,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Einheit'),
                    items: Units.all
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
            const SizedBox(height: 12),
            DropdownButtonFormField<Department>(
              key: ValueKey(_department),
              initialValue: _department,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Abteilung'),
              items: Department.values
                  .map(
                    (department) => DropdownMenuItem(
                      value: department,
                      child: Text(department.label),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  _department = value;
                  _departmentChosen = true;
                });
              },
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.add),
              label: const Text('Zum Vorrat hinzufügen'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConsumePantrySheet extends StatefulWidget {
  const _ConsumePantrySheet({required this.item});
  final PantryItem item;

  @override
  State<_ConsumePantrySheet> createState() => _ConsumePantrySheetState();
}

class _ConsumePantrySheetState extends State<_ConsumePantrySheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _quantity;

  @override
  void initState() {
    super.initState();
    final amount = _quantityStep(widget.item.unit);
    _quantity = TextEditingController(
      text: Quantities.formatNumber(
        amount > widget.item.quantity ? widget.item.quantity : amount,
      ),
    );
  }

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final amount = double.parse(_quantity.text.trim().replaceAll(',', '.'));
    Navigator.of(context).pop(amount);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(
              '${item.name} verbrauchen',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Vorhanden: ${Quantities.formatNumber(item.quantity)} ${item.unit}',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _quantity,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Verbrauch in ${item.unit}',
              ),
              validator: (value) {
                final number = double.tryParse(
                  (value ?? '').trim().replaceAll(',', '.'),
                );
                if (number == null || !number.isFinite || number <= 0) {
                  return 'Bitte Menge > 0 eingeben';
                }
                if (number > item.quantity) {
                  return 'Maximal ${Quantities.formatNumber(item.quantity)} ${item.unit} vorhanden';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            Text(
              'Wenn der Vorrat aufgebraucht wird, kannst du das Lebensmittel direkt auf die Einkaufsliste setzen.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check),
              label: const Text('Verbrauch speichern'),
            ),
          ],
        ),
      ),
    );
  }
}
