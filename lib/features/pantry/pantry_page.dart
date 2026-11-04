import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:uuid/uuid.dart';

// FoodLog 0.7: eigenständige, offlinefähige Vorratsverwaltung.
// Die bestehende Rezeptdatenbank wird nicht verändert.

const _categories = <String>[
  'Obst & Gemüse',
  'Milchprodukte & Eier',
  'Brot & Getreide',
  'Fleisch & Fisch',
  'Konserven & Gläser',
  'Gewürze & Backen',
  'Getränke',
  'Tiefkühlkost',
  'Sonstiges',
];

const _locations = <String>[
  'Kühlschrank',
  'Gefrierschrank',
  'Vorratsschrank',
  'Sonstiges',
];

const _units = <String>[
  'Stück',
  'g',
  'kg',
  'ml',
  'l',
  'Packung',
  'Dose',
  'Glas',
  'Bund',
];

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

String _dateToDb(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String _displayDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}.'
    '${date.month.toString().padLeft(2, '0')}.${date.year}';

String _displayQuantity(double value) {
  final whole = value.truncateToDouble();
  if (value == whole) return whole.toInt().toString();
  return value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '').replaceAll('.', ',');
}

IconData _categoryIcon(String category) {
  switch (category) {
    case 'Obst & Gemüse':
      return Icons.eco_outlined;
    case 'Milchprodukte & Eier':
      return Icons.egg_outlined;
    case 'Brot & Getreide':
      return Icons.bakery_dining_outlined;
    case 'Fleisch & Fisch':
      return Icons.set_meal_outlined;
    case 'Konserven & Gläser':
      return Icons.inventory_2_outlined;
    case 'Gewürze & Backen':
      return Icons.spa_outlined;
    case 'Getränke':
      return Icons.local_drink_outlined;
    case 'Tiefkühlkost':
      return Icons.ac_unit_outlined;
    default:
      return Icons.kitchen_outlined;
  }
}

class PantryItem {
  const PantryItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.category,
    required this.location,
    required this.note,
    required this.bestBefore,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final double quantity;
  final String unit;
  final String category;
  final String location;
  final String note;
  final DateTime? bestBefore;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class PantryStorage {
  sqlite.Database? _database;

  Future<void> initialize() async {
    if (_database != null) return;
    final directory = await getApplicationDocumentsDirectory();
    final path = p.join(directory.path, 'foodlog_pantry.db');
    final database = sqlite.sqlite3.open(path);
    try {
      database.execute('''
        CREATE TABLE IF NOT EXISTS pantry_items (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          quantity REAL NOT NULL,
          unit TEXT NOT NULL,
          category TEXT NOT NULL,
          location TEXT NOT NULL,
          note TEXT NOT NULL DEFAULT '',
          best_before TEXT,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL
        )
      ''');
      _database = database;
    } catch (_) {
      database.close();
      rethrow;
    }
  }

  sqlite.Database get _db {
    final database = _database;
    if (database == null) {
      throw StateError('Die Vorratsdatenbank ist nicht geöffnet.');
    }
    return database;
  }

  List<PantryItem> getItems() {
    final rows = _db.select('''
      SELECT id, name, quantity, unit, category, location, note,
             best_before, created_at, updated_at
      FROM pantry_items
      ORDER BY updated_at DESC, name COLLATE NOCASE ASC
    ''');
    return rows.map((row) {
      final bestBeforeString = row['best_before'] as String?;
      return PantryItem(
        id: row['id'] as String,
        name: row['name'] as String,
        quantity: (row['quantity'] as num).toDouble(),
        unit: row['unit'] as String,
        category: row['category'] as String,
        location: row['location'] as String,
        note: row['note'] as String,
        bestBefore: bestBeforeString == null
            ? null
            : DateTime.tryParse(bestBeforeString),
        createdAt: DateTime.parse(row['created_at'] as String),
        updatedAt: DateTime.parse(row['updated_at'] as String),
      );
    }).toList();
  }

  void save(PantryItem item) {
    _db.execute(
      '''
      INSERT OR REPLACE INTO pantry_items
        (id, name, quantity, unit, category, location,
         note, best_before, created_at, updated_at)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        item.id,
        item.name,
        item.quantity,
        item.unit,
        item.category,
        item.location,
        item.note,
        item.bestBefore == null ? null : _dateToDb(item.bestBefore!),
        item.createdAt.toIso8601String(),
        item.updatedAt.toIso8601String(),
      ],
    );
  }

  void delete(String id) {
    _db.execute('DELETE FROM pantry_items WHERE id = ?', [id]);
  }

  void dispose() {
    _database?.close();
    _database = null;
  }
}

enum _PantrySort { recentlyUpdated, name, bestBefore }

class PantryPage extends StatefulWidget {
  const PantryPage({super.key});

  @override
  State<PantryPage> createState() => _PantryPageState();
}

class _PantryPageState extends State<PantryPage> {
  final PantryStorage _storage = PantryStorage();
  final TextEditingController _searchController = TextEditingController();
  final Uuid _uuid = const Uuid();

  List<PantryItem> _items = [];
  bool _loading = true;
  String? _error;
  String _search = '';
  String? _selectedCategory;
  String? _selectedLocation;
  _PantrySort _sort = _PantrySort.recentlyUpdated;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await _storage.initialize();
      if (!mounted) {
        _storage.dispose();
        return;
      }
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
    _storage.dispose();
    super.dispose();
  }

  Future<void> _openEditor([PantryItem? existing]) async {
    final item = await showModalBottomSheet<PantryItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _PantryEditorSheet(existing: existing, idGenerator: _uuid),
    );
    if (!mounted || item == null) return;
    try {
      _storage.save(item);
      _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(existing == null
              ? '${item.name} zum Vorrat hinzugefügt'
              : '${item.name} aktualisiert'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Speichern fehlgeschlagen: $error')),
      );
    }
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${item.name} entfernt')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Löschen fehlgeschlagen: $error')),
      );
    }
  }

  List<PantryItem> get _visibleItems {
    final query = _search.toLowerCase().trim();
    final visible = _items.where((item) {
      if (_selectedCategory != null && item.category != _selectedCategory) {
        return false;
      }
      if (_selectedLocation != null && item.location != _selectedLocation) {
        return false;
      }
      if (query.isEmpty) return true;
      return item.name.toLowerCase().contains(query) ||
          item.category.toLowerCase().contains(query) ||
          item.location.toLowerCase().contains(query) ||
          item.note.toLowerCase().contains(query);
    }).toList();

    switch (_sort) {
      case _PantrySort.recentlyUpdated:
        visible.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      case _PantrySort.name:
        visible.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      case _PantrySort.bestBefore:
        visible.sort((a, b) {
          if (a.bestBefore == null && b.bestBefore == null) {
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          }
          if (a.bestBefore == null) return 1;
          if (b.bestBefore == null) return -1;
          return a.bestBefore!.compareTo(b.bestBefore!);
        });
    }
    return visible;
  }

  int get _dueSoonCount => _items.where((item) {
    final bestBefore = item.bestBefore;
    if (bestBefore == null) return false;
    final days = _dateOnly(bestBefore).difference(_dateOnly(DateTime.now())).inDays;
    return days <= 3;
  }).length;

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
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 10),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }

  Widget _filters() {
    final hasFilters = _selectedCategory != null ||
        _selectedLocation != null ||
        _search.isNotEmpty;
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
                key: ValueKey('category-${_selectedCategory ?? 'all'}'),
                initialValue: _selectedCategory ?? '',
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Kategorie',
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
                items: [
                  const DropdownMenuItem(value: '', child: Text('Alle')),
                  ..._categories.map(
                    (category) => DropdownMenuItem(
                      value: category,
                      child: Text(category, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
                onChanged: (value) => setState(() {
                  _selectedCategory = value == null || value.isEmpty ? null : value;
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
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
                  _selectedLocation = value == null || value.isEmpty ? null : value;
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
                    _selectedCategory = null;
                    _selectedLocation = null;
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
                PopupMenuItem(
                  value: _PantrySort.name,
                  child: Text('Name A–Z'),
                ),
                PopupMenuItem(
                  value: _PantrySort.bestBefore,
                  child: Text('MHD zuerst'),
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
    final days = item.bestBefore == null
        ? null
        : _dateOnly(item.bestBefore!)
            .difference(_dateOnly(DateTime.now()))
            .inDays;
    String? dateInfo;
    Color? dateColor;
    if (days != null) {
      if (days < 0) {
        dateInfo = 'MHD seit ${-days} T. überschritten';
        dateColor = theme.colorScheme.error;
      } else if (days == 0) {
        dateInfo = 'MHD heute';
        dateColor = const Color(0xFFB66A12);
      } else if (days <= 3) {
        dateInfo = 'MHD in $days T.';
        dateColor = const Color(0xFFB66A12);
      } else {
        dateInfo = 'MHD ${_displayDate(item.bestBefore!)}';
        dateColor = theme.colorScheme.onSurfaceVariant;
      }
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openEditor(item),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 6, 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  _categoryIcon(item.category),
                  color: theme.colorScheme.primary,
                  size: 25,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${_displayQuantity(item.quantity)} ${item.unit} · ${item.location}',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.category,
                      style: theme.textTheme.bodySmall,
                    ),
                    if (dateInfo != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.event_outlined, size: 15, color: dateColor),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              dateInfo,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: dateColor,
                                fontWeight: days != null && days <= 3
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
            style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'Alles im Blick, was du zu Hause hast.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 22),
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
                label: 'MHD bis 3 Tage',
                color: const Color(0xFFB66A12),
              ),
            ],
          ),
          const SizedBox(height: 24),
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
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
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

class _PantryEditorSheet extends StatefulWidget {
  const _PantryEditorSheet({required this.existing, required this.idGenerator});

  final PantryItem? existing;
  final Uuid idGenerator;

  @override
  State<_PantryEditorSheet> createState() => _PantryEditorSheetState();
}

class _PantryEditorSheetState extends State<_PantryEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _quantityController;
  late final TextEditingController _noteController;
  late String _unit;
  late String _category;
  late String _location;
  DateTime? _bestBefore;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _quantityController = TextEditingController(
      text: existing == null ? '1' : _displayQuantity(existing.quantity),
    );
    _noteController = TextEditingController(text: existing?.note ?? '');
    _unit = _units.contains(existing?.unit) ? existing!.unit : 'Stück';
    _category = _categories.contains(existing?.category)
        ? existing!.category
        : 'Sonstiges';
    _location = _locations.contains(existing?.location)
        ? existing!.location
        : 'Vorratsschrank';
    _bestBefore = existing?.bestBefore;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _chooseBestBefore() async {
    final now = DateTime.now();
    final result = await showDatePicker(
      context: context,
      initialDate: _bestBefore ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 30, 12, 31),
      helpText: 'Mindesthaltbarkeitsdatum',
      cancelText: 'Abbrechen',
      confirmText: 'Übernehmen',
    );
    if (!mounted || result == null) return;
    setState(() => _bestBefore = _dateOnly(result));
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final now = DateTime.now();
    final existing = widget.existing;
    final quantity = double.parse(_quantityController.text.trim().replaceAll(',', '.'));
    final item = PantryItem(
      id: existing?.id ?? widget.idGenerator.v4(),
      name: _nameController.text.trim(),
      quantity: quantity,
      unit: _unit,
      category: _category,
      location: _location,
      note: _noteController.text.trim(),
      bestBefore: _bestBefore,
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
                          ? 'Lebensmittel hinzufügen'
                          : 'Lebensmittel bearbeiten',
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
                autofocus: false,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'Lebensmittel *',
                  hintText: 'z. B. Milch, Tomaten, Nudeln',
                  prefixIcon: Icon(Icons.restaurant_outlined),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Bitte Lebensmittel eingeben';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: _quantityController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Menge *',
                        hintText: '1,5',
                      ),
                      validator: (value) {
                        final amount = double.tryParse(
                          (value ?? '').trim().replaceAll(',', '.'),
                        );
                        if (amount == null || !amount.isFinite || amount <= 0) {
                          return 'Menge > 0';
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
                      items: _units
                          .map((unit) => DropdownMenuItem(
                                value: unit,
                                child: Text(unit, overflow: TextOverflow.ellipsis),
                              ))
                          .toList(),
                      onChanged: (value) {
                        if (value != null) setState(() => _unit = value);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _category,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Kategorie',
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                items: _categories
                    .map((category) => DropdownMenuItem(
                          value: category,
                          child: Text(category),
                        ))
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _category = value);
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
                    .map((location) => DropdownMenuItem(
                          value: location,
                          child: Text(location),
                        ))
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _location = value);
                },
              ),
              const SizedBox(height: 20),
              Text('Mindesthaltbarkeitsdatum', style: theme.textTheme.titleMedium),
              const SizedBox(height: 5),
              Text(
                'Optional. Ein überschrittenes MHD bedeutet nicht automatisch, dass das Lebensmittel verdorben ist.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _chooseBestBefore,
                icon: const Icon(Icons.calendar_month_outlined),
                label: Text(_bestBefore == null
                    ? 'MHD auswählen (optional)'
                    : _displayDate(_bestBefore!)),
              ),
              if (_bestBefore != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _bestBefore = null),
                    icon: const Icon(Icons.close, size: 18),
                    label: const Text('MHD entfernen'),
                  ),
                ),
              const SizedBox(height: 12),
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
                label: Text(widget.existing == null
                    ? 'Zum Vorrat hinzufügen'
                    : 'Änderungen speichern'),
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
