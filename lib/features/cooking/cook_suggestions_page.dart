import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../pantry/pantry_page.dart';
import '../recipes/recipes_page.dart';
import '../shopping/shopping_storage.dart';

// FoodLog 0.9: Abgleich zwischen bestehenden Rezepten und Vorräten.
// Alle Daten werden ausschließlich gelesen, bis ein Nutzer ausdrücklich
// fehlende Zutaten zur Einkaufsliste hinzufügt.

enum _IngredientState { available, missing, insufficient, verify }

class _Quantity {
  const _Quantity(this.value, this.unit);

  final double value;
  final String unit;
}

class _Requirement {
  const _Requirement({
    required this.original,
    required this.name,
    required this.quantity,
  });

  final String original;
  final String name;
  final _Quantity? quantity;
}

class _IngredientResult {
  const _IngredientResult({
    required this.requirement,
    required this.state,
    required this.displayNeeded,
    this.shortfall,
    this.note = '',
  });

  final _Requirement requirement;
  final _IngredientState state;
  final String displayNeeded;
  final _Quantity? shortfall;
  final String note;
}

class _RecipeMatch {
  const _RecipeMatch(this.recipe, this.servings, this.ingredients);

  final Recipe recipe;
  final int servings;
  final List<_IngredientResult> ingredients;

  int get available => ingredients
      .where((item) => item.state == _IngredientState.available)
      .length;

  int get missing => ingredients
      .where((item) =>
          item.state == _IngredientState.missing ||
          item.state == _IngredientState.insufficient)
      .length;

  int get verify => ingredients
      .where((item) => item.state == _IngredientState.verify)
      .length;

  bool get ready => ingredients.isNotEmpty && missing == 0 && verify == 0;

  List<_IngredientResult> get canShop => ingredients
      .where((item) =>
          item.state == _IngredientState.missing ||
          item.state == _IngredientState.insufficient)
      .toList();
}

class _ShoppingNeed {
  _ShoppingNeed({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.placeholder,
  });

  final String name;
  double quantity;
  final String unit;
  bool placeholder;
}

class _IngredientMatcher {
  static const Map<String, String> _aliases = {
    'eier': 'ei',
    'ei': 'ei',
    'zwiebeln': 'zwiebel',
    'zwiebel': 'zwiebel',
    'tomaten': 'tomate',
    'tomate': 'tomate',
    'kartoffeln': 'kartoffel',
    'kartoffel': 'kartoffel',
    'karotten': 'karotte',
    'karotte': 'karotte',
    'moehren': 'karotte',
    'moehre': 'karotte',
    'paprikas': 'paprika',
    'paprika': 'paprika',
    'gurken': 'gurke',
    'gurke': 'gurke',
    'aepfel': 'apfel',
    'apfel': 'apfel',
    'bananen': 'banane',
    'banane': 'banane',
    'nudeln': 'nudel',
    'nudel': 'nudel',
    'knoblauchzehen': 'knoblauch',
    'knoblauchzehe': 'knoblauch',
    'knoblauch': 'knoblauch',
  };

  static const Map<String, String> _units = {
    'g': 'g',
    'gramm': 'g',
    'kg': 'kg',
    'kilogramm': 'kg',
    'mg': 'mg',
    'ml': 'ml',
    'milliliter': 'ml',
    'l': 'l',
    'liter': 'l',
    'el': 'EL',
    'essloeffel': 'EL',
    'tl': 'TL',
    'teeloeffel': 'TL',
    'stueck': 'Stück',
    'stk': 'Stück',
    'st': 'Stück',
    'packung': 'Packung',
    'packungen': 'Packung',
    'paeckchen': 'Packung',
    'pck': 'Packung',
    'pkg': 'Packung',
    'dose': 'Dose',
    'dosen': 'Dose',
    'glas': 'Glas',
    'glaeser': 'Glas',
    'bund': 'Bund',
    'prise': 'Prise',
    'prisen': 'Prise',
    'zehe': 'Stück',
    'zehen': 'Stück',
  };

  static String _simplify(String text) => text
      .trim()
      .toLowerCase()
      .replaceAll('ä', 'ae')
      .replaceAll('ö', 'oe')
      .replaceAll('ü', 'ue')
      .replaceAll('ß', 'ss')
      .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static String _nameKey(String input) {
    var name = input
        .replaceAll(RegExp(r'\([^)]*\)'), ' ')
        .replaceAll(RegExp(r',.*$'), '')
        .replaceAll(RegExp(r'\bnach geschmack\b', caseSensitive: false), '')
        .trim();
    name = _simplify(name);
    for (final adjective in const [
      'frische ',
      'frischer ',
      'frisches ',
      'frischen ',
      'gehackte ',
      'gehackter ',
      'gehacktes ',
      'geschnittene ',
      'geschnittenen ',
      'geriebener ',
      'geriebene ',
      'etwas ',
    ]) {
      if (name.startsWith(adjective)) {
        name = name.substring(adjective.length).trim();
      }
    }
    return _aliases[name] ?? name;
  }

  static double? _number(String input) {
    final value = input.replaceAll(',', '.').trim();
    if (value.contains(' ')) {
      final parts = value.split(RegExp(r'\s+'));
      if (parts.length == 2) {
        final whole = double.tryParse(parts[0]);
        final fraction = _number(parts[1]);
        if (whole != null && fraction != null) return whole + fraction;
      }
    }
    if (value.contains('/')) {
      final parts = value.split('/');
      if (parts.length == 2) {
        final numerator = double.tryParse(parts[0]);
        final denominator = double.tryParse(parts[1]);
        if (numerator != null && denominator != null && denominator > 0) {
          return numerator / denominator;
        }
      }
      return null;
    }
    return double.tryParse(value);
  }

  static _Requirement parse(String original, int baseServings, int servings) {
    final clean = original.trim();
    final match = RegExp(
      r'^(\d+\s+\d+\s*/\s*\d+|\d+\s*/\s*\d+|\d+(?:[.,]\d+)?)\s*(.*)$',
      caseSensitive: false,
    ).firstMatch(clean);
    if (match == null) {
      return _Requirement(original: clean, name: clean, quantity: null);
    }
    final parsedNumber = _number(match.group(1)!);
    if (parsedNumber == null || parsedNumber <= 0) {
      return _Requirement(original: clean, name: clean, quantity: null);
    }
    final remainder = (match.group(2) ?? '').trim();
    if (remainder.isEmpty) {
      return _Requirement(original: clean, name: clean, quantity: null);
    }
    final parts = remainder.split(RegExp(r'\s+'));
    final normalizedUnit = _simplify(parts.first);
    final unit = _units[normalizedUnit];
    final name = unit != null && parts.length > 1
        ? parts.skip(1).join(' ')
        : remainder;
    // Ist eine Zahl ohne Einheit angegeben, behandeln wir sie als Stück.
    // Bei nicht unterstützten Einheiten entscheidet die Person selbst.
    final quantity = _Quantity(
      parsedNumber * servings / (baseServings > 0 ? baseServings : 1),
      unit ?? 'Stück',
    );
    return _Requirement(original: clean, name: name, quantity: quantity);
  }

  static _Quantity? _baseQuantity(double value, String unit) {
    if (!value.isFinite || value < 0) return null;
    final normalizedUnit = _units[_simplify(unit)];
    switch (normalizedUnit) {
      case 'kg':
        return _Quantity(value * 1000, 'g');
      case 'mg':
        return _Quantity(value / 1000, 'g');
      case 'g':
        return _Quantity(value, 'g');
      case 'l':
        return _Quantity(value * 1000, 'ml');
      case 'ml':
        return _Quantity(value, 'ml');
      case 'EL':
        return _Quantity(value * 15, 'ml');
      case 'TL':
        return _Quantity(value * 5, 'ml');
      case 'Prise':
        return null;
      case null:
        return null;
      default:
        return _Quantity(value, normalizedUnit);
    }
  }

  static String formatAmount(double value) {
    if ((value - value.round()).abs() < 0.00001) {
      return value.round().toString();
    }
    return value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '').replaceAll('.', ',');
  }

  static String formatQuantity(_Quantity quantity) =>
      '${formatAmount(quantity.value)} ${quantity.unit}';

  static _RecipeMatch match(Recipe recipe, List<PantryItem> pantry, int servings) {
    // Pro Rezept Mengen reservieren: Die gleiche Vorratsmenge darf nicht
    // für zwei Zutatenzeilen doppelt gezählt werden.
    final remaining = <String, double>{
      for (final item in pantry) item.id: item.quantity,
    };
    final result = <_IngredientResult>[];

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    for (final raw in recipe.ingredients) {
      final requirement = parse(raw, recipe.servings, servings);
      final required = requirement.quantity;
      final key = _nameKey(requirement.name);
      final options = pantry.where((item) =>
          key.isNotEmpty && _nameKey(item.name) == key && item.quantity > 0).toList();
      final displayNeeded = required == null
          ? requirement.original
          : '${formatQuantity(required)} ${requirement.name}';

      if (options.isEmpty) {
        final base = required == null
            ? null
            : _baseQuantity(required.value, required.unit);
        result.add(_IngredientResult(
          requirement: requirement,
          state: _IngredientState.missing,
          displayNeeded: displayNeeded,
          shortfall: base,
          note: required == null || base == null
              ? 'Menge unklar – beim Einkauf kontrollieren'
              : 'Nicht im Vorrat',
        ));
        continue;
      }

      final freshOptions = options.where((item) {
        final date = item.bestBefore;
        if (date == null) return true;
        return !DateTime(date.year, date.month, date.day).isBefore(today);
      }).toList();
      final hasOldMhd = freshOptions.length != options.length;
      if (freshOptions.isEmpty) {
        result.add(_IngredientResult(
          requirement: requirement,
          state: _IngredientState.verify,
          displayNeeded: displayNeeded,
          note: 'MHD überschritten – Verwendbarkeit prüfen',
        ));
        continue;
      }

      final wanted = required == null
          ? null
          : _baseQuantity(required.value, required.unit);
      if (wanted == null) {
        result.add(_IngredientResult(
          requirement: requirement,
          state: _IngredientState.verify,
          displayNeeded: displayNeeded,
          note: 'Vorhanden, benötigte Menge bitte prüfen',
        ));
        continue;
      }

      final comparable = <PantryItem>[];
      var available = 0.0;
      for (final item in freshOptions) {
        final stock = _baseQuantity(remaining[item.id] ?? 0, item.unit);
        if (stock != null && stock.unit == wanted.unit) {
          comparable.add(item);
          available += stock.value;
        }
      }

      if (comparable.isEmpty) {
        result.add(_IngredientResult(
          requirement: requirement,
          state: _IngredientState.verify,
          displayNeeded: displayNeeded,
          note: 'Einheit im Vorrat passt nicht – bitte prüfen',
        ));
        continue;
      }

      var toReserve = wanted.value;
      for (final item in comparable) {
        final quantity = _baseQuantity(remaining[item.id] ?? 0, item.unit)!;
        if (quantity.value <= 0.00001 || toReserve <= 0.00001) continue;
        final take = quantity.value < toReserve ? quantity.value : toReserve;
        final usedInOriginalUnit = take / quantity.value * (remaining[item.id] ?? 0);
        final newRemaining = (remaining[item.id] ?? 0) - usedInOriginalUnit;
        remaining[item.id] = newRemaining > 0 ? newRemaining : 0.0;
        toReserve -= take;
        if (toReserve < 0.00001) break;
      }

      if (available + 0.00001 >= wanted.value) {
        result.add(_IngredientResult(
          requirement: requirement,
          state: _IngredientState.available,
          displayNeeded: displayNeeded,
          note: 'Ausreichend vorhanden',
        ));
      } else if (hasOldMhd) {
        result.add(_IngredientResult(
          requirement: requirement,
          state: _IngredientState.verify,
          displayNeeded: displayNeeded,
          note: 'Ein Teil des Vorrats hat das MHD überschritten – Menge prüfen',
        ));
      } else {
        final shortfall = wanted.value - available;
        result.add(_IngredientResult(
          requirement: requirement,
          state: _IngredientState.insufficient,
          displayNeeded: displayNeeded,
          shortfall: _Quantity(shortfall, wanted.unit),
          note: 'Es fehlen ${formatQuantity(_Quantity(shortfall, wanted.unit))}',
        ));
      }
    }
    return _RecipeMatch(recipe, servings, result);
  }
}

class CookSuggestionsPage extends StatefulWidget {
  const CookSuggestionsPage({super.key});

  @override
  State<CookSuggestionsPage> createState() => _CookSuggestionsPageState();
}

class _CookSuggestionsPageState extends State<CookSuggestionsPage> {
  final RecipeStorage _recipeStorage = RecipeStorage();
  final PantryStorage _pantryStorage = PantryStorage();
  final ShoppingStorage _shoppingStorage = ShoppingStorage();

  List<Recipe> _recipes = [];
  List<PantryItem> _pantry = [];
  bool _loading = true;
  bool _recipesInitialized = false;
  bool _pantryInitialized = false;
  bool _shoppingInitialized = false;
  String? _error;
  String _filter = 'all';
  bool _showOnlyFavorites = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      if (!_recipesInitialized) {
        await _recipeStorage.initialize();
        _recipesInitialized = true;
      }
      if (!_pantryInitialized) {
        await _pantryStorage.initialize();
        _pantryInitialized = true;
      }
      if (!_shoppingInitialized) {
        await _shoppingStorage.initialize();
        _shoppingInitialized = true;
      }
      if (!mounted) return;
      final recipes = _recipeStorage.getRecipes();
      final pantry = _pantryStorage.getItems();
      if (!mounted) return;
      setState(() {
        _recipes = recipes;
        _pantry = pantry;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _recipeStorage.dispose();
    _pantryStorage.dispose();
    _shoppingStorage.dispose();
    super.dispose();
  }

  List<_RecipeMatch> get _matches {
    final matches = _recipes
        .map((recipe) => _IngredientMatcher.match(
            recipe, _pantry, recipe.servings > 0 ? recipe.servings : 1))
        .where((match) => !_showOnlyFavorites || match.recipe.favorite)
        .where((match) {
          switch (_filter) {
            case 'ready':
              return match.ready;
            case 'almost':
              return !match.ready && match.missing > 0 && match.missing <= 2;
            case 'verify':
              return match.verify > 0;
            default:
              return true;
          }
        })
        .toList();

    matches.sort((a, b) {
      if (a.ingredients.isEmpty != b.ingredients.isEmpty) {
        return a.ingredients.isEmpty ? 1 : -1;
      }
      final byMissing = a.missing.compareTo(b.missing);
      if (byMissing != 0) return byMissing;
      final byVerify = a.verify.compareTo(b.verify);
      if (byVerify != 0) return byVerify;
      final byAvailable = b.available.compareTo(a.available);
      if (byAvailable != 0) return byAvailable;
      return a.recipe.title.toLowerCase().compareTo(b.recipe.title.toLowerCase());
    });
    return matches;
  }

  String _matchSubtitle(_RecipeMatch match) {
    if (match.ingredients.isEmpty) return 'Noch keine Zutaten im Rezept';
    if (match.ready) return 'Alle Zutaten in ausreichender Menge vorhanden';
    if (match.missing == 0) return 'Mengen oder Einheiten bitte prüfen';
    return '${match.missing} fehlen · ${match.verify} zu prüfen';
  }

  Color _matchColor(_RecipeMatch match, ColorScheme colors) {
    if (match.ready) return colors.primary;
    if (match.missing == 0) return colors.tertiary;
    return colors.error;
  }

  Widget _cover(Recipe recipe, {double? height}) {
    final photos = _recipeStorage.getPhotos(recipe.id);
    RecipePhoto? photo;
    for (final item in photos) {
      if (item.stepIndex == -1) {
        photo = item;
        break;
      }
    }
    if (photo == null) {
      return Container(
        height: height,
        color: Theme.of(context).colorScheme.primaryContainer,
        alignment: Alignment.center,
        child: Icon(Icons.restaurant_menu,
            size: 44, color: Theme.of(context).colorScheme.onPrimaryContainer),
      );
    }
    return Image.file(
      File(photo.path),
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, error, stackTrace) => Container(
        height: height,
        alignment: Alignment.center,
        child: const Icon(Icons.broken_image_outlined, size: 40),
      ),
    );
  }

  Future<void> _addMissing(_RecipeMatch match) async {
    if (match.canShop.isEmpty) return;

    // Gleiche Zutatenzeilen zusammenfassen, bevor wir Einkaufsmengen speichern.
    final combined = <String, _ShoppingNeed>{};
    for (final entry in match.canShop) {
      final needed = entry.shortfall ?? const _Quantity(1, 'Stück');
      final name = entry.requirement.name.trim();
      final key = '${name.toLowerCase()}|${needed.unit}';
      final previous = combined[key];
      if (previous == null) {
        combined[key] = _ShoppingNeed(
          name: name,
          quantity: needed.value,
          unit: needed.unit,
          placeholder: entry.shortfall == null,
        );
      } else {
        previous.quantity += needed.value;
        previous.placeholder = previous.placeholder || entry.shortfall == null;
      }
    }
    final needs = combined.values.toList();

    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Zum Einkauf hinzufügen?'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              const Text('Die fehlenden Zutaten werden auf die Einkaufsliste übernommen:'),
              const SizedBox(height: 10),
              ...needs.map((item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      '• ${_IngredientMatcher.formatAmount(item.quantity)} ${item.unit} ${item.name}'
                      '${item.placeholder ? ' (Platzhalter, bitte prüfen)' : ''}',
                    ),
                  )),
              const SizedBox(height: 10),
              const Text('Unklare Mengen erhalten 1 Stück als Platzhalter. Bitte diese Artikel anschließend bearbeiten. Bereits offene gleiche Artikel werden bei Bedarf auf die benötigte Mindestmenge erhöht, nie verringert.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hinzufügen'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;

    try {
      final existingByKey = <String, ShoppingItem>{};
      for (final item in _shoppingStorage.getItems()) {
        if (item.completed) continue;
        final key = '${item.name.toLowerCase().trim()}|${item.unit}';
        existingByKey.putIfAbsent(key, () => item);
      }
      var added = 0;
      var updated = 0;
      var unchanged = 0;
      for (final item in needs) {
        final key = '${item.name.toLowerCase()}|${item.unit}';
        final existing = existingByKey[key];
        if (existing == null) {
          _shoppingStorage.add(
            name: item.name,
            quantity: item.quantity,
            unit: item.unit,
          );
          added++;
        } else if (existing.quantity + 0.00001 < item.quantity) {
          _shoppingStorage.update(
            existing.id,
            name: existing.name,
            quantity: item.quantity,
            unit: existing.unit,
          );
          updated++;
        } else {
          unchanged++;
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('$added neu · $updated ergänzt · $unchanged bereits vorhanden'),
      ));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Einkaufsliste konnte nicht aktualisiert werden: $error'),
      ));
    }
  }

  void _showRecipe(_RecipeMatch baseMatch) {
    var servings = baseMatch.servings;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, updateSheet) {
          final recipe = baseMatch.recipe;
          final match = _IngredientMatcher.match(recipe, _pantry, servings);
          return FractionallySizedBox(
            heightFactor: 0.94,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
              children: [
                Text(recipe.title, style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: _cover(recipe, height: 190),
                ),
                const SizedBox(height: 14),
                if (recipe.description.isNotEmpty) ...[
                  Text(recipe.description),
                  const SizedBox(height: 10),
                ],
                Wrap(
                  spacing: 8,
                  children: [
                    Chip(avatar: const Icon(Icons.schedule_outlined, size: 18), label: Text('${recipe.minutes} Min.')),
                    Chip(
                      avatar: Icon(match.ready ? Icons.check_circle_outline : Icons.inventory_2_outlined, size: 18),
                      label: Text(match.ready ? 'Alles da' : '${match.missing} fehlen'),
                    ),
                  ],
                ),
                Row(
                  children: [
                    const Expanded(child: Text('Portionen', style: TextStyle(fontWeight: FontWeight.w600))),
                    IconButton(
                      onPressed: servings > 1 ? () => updateSheet(() => servings--) : null,
                      tooltip: 'Eine Portion weniger',
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text('$servings', style: Theme.of(context).textTheme.titleLarge),
                    IconButton(
                      onPressed: servings < 99 ? () => updateSheet(() => servings++) : null,
                      tooltip: 'Eine Portion mehr',
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
                const Text('Vorratsmengen werden für die gewählten Portionen verglichen.'),
                const SizedBox(height: 20),
                Text('Zutatenabgleich', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (match.ingredients.isEmpty)
                  const Text('Dieses Rezept enthält noch keine Zutaten.'),
                ...match.ingredients.map((item) {
                  final state = item.state;
                  final IconData icon;
                  final Color color;
                  switch (state) {
                    case _IngredientState.available:
                      icon = Icons.check_circle_outline;
                      color = Colors.green.shade700;
                    case _IngredientState.verify:
                      icon = Icons.help_outline;
                      color = Colors.orange.shade800;
                    case _IngredientState.missing:
                    case _IngredientState.insufficient:
                      icon = Icons.error_outline;
                      color = Theme.of(context).colorScheme.error;
                  }
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(icon, color: color),
                    title: Text(item.displayNeeded),
                    subtitle: Text(item.note),
                  );
                }),
                const SizedBox(height: 14),
                if (match.canShop.isNotEmpty)
                  FilledButton.icon(
                    onPressed: () => _addMissing(match),
                    icon: const Icon(Icons.add_shopping_cart),
                    label: const Text('Fehlende Zutaten zum Einkauf'),
                  ),
                if (match.verify > 0 ||
                    match.canShop.any((item) => item.shortfall == null))
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text('Bei unklaren Mengen werden Einkaufs-Platzhalter erstellt. Bitte Angaben und MHD vor dem Kochen kontrollieren.'),
                  ),
                const SizedBox(height: 24),
                Text('Zubereitung', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (recipe.steps.isEmpty)
                  const Text('Noch keine Schritte eingetragen.'),
                ...recipe.steps.asMap().entries.map((entry) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(radius: 16, child: Text('${entry.key + 1}')),
                      title: Text(entry.value),
                    )),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _recipeCard(_RecipeMatch match) {
    final colors = Theme.of(context).colorScheme;
    final statusColor = _matchColor(match, colors);
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showRecipe(match),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cover(match.recipe, height: 155),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(match.recipe.title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(_matchSubtitle(match), style: TextStyle(color: statusColor)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Chip(
                        avatar: const Icon(Icons.schedule_outlined, size: 18),
                        label: Text('${match.recipe.minutes} Min.'),
                        visualDensity: VisualDensity.compact,
                      ),
                      Chip(
                        avatar: const Icon(Icons.people_outline, size: 18),
                        label: Text('${match.servings} Portionen'),
                        visualDensity: VisualDensity.compact,
                      ),
                      Chip(
                        avatar: Icon(match.ready ? Icons.check_circle_outline : Icons.restaurant_menu, size: 18),
                        label: Text('${match.available}/${match.ingredients.length} sicher da'),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Was kann ich kochen?')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Die Rezeptvorschläge konnten nicht geladen werden.'),
              const SizedBox(height: 12),
              SelectableText(_error!),
              const SizedBox(height: 14),
              FilledButton(onPressed: _reload, child: const Text('Erneut versuchen')),
            ]),
          ),
        ),
      );
    }

    final matches = _matches;
    final totalReady = _recipes
        .where((recipe) => _IngredientMatcher.match(
              recipe, _pantry, recipe.servings > 0 ? recipe.servings : 1,
            ).ready)
        .length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Was kann ich kochen?'),
        actions: [
          IconButton(
            tooltip: 'Vorrat und Rezepte neu einlesen',
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 36),
          children: [
            Text('Kochen mit deinem Vorrat',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text(
              '$totalReady von ${_recipes.length} Rezepten haben eindeutig ausreichend Zutaten.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            const Text('Der Abgleich erkennt eindeutige Mengen und Einheiten. Unklare Zutaten werden markiert und nicht als sicher vorhanden gezählt.'),
            const SizedBox(height: 16),
            if (_pantry.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    const Icon(Icons.kitchen_outlined),
                    const SizedBox(width: 12),
                    const Expanded(child: Text('Dein Vorrat ist noch leer. Erfasse Lebensmittel unter „Vorrat“ und aktualisiere die Vorschläge.')),
                  ]),
                ),
              ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Alle'),
                  selected: _filter == 'all',
                  onSelected: (_) => setState(() => _filter = 'all'),
                ),
                ChoiceChip(
                  label: const Text('Alles vorhanden'),
                  selected: _filter == 'ready',
                  onSelected: (_) => setState(() => _filter = 'ready'),
                ),
                ChoiceChip(
                  label: const Text('Max. 2 fehlen'),
                  selected: _filter == 'almost',
                  onSelected: (_) => setState(() => _filter = 'almost'),
                ),
                ChoiceChip(
                  label: const Text('Bitte prüfen'),
                  selected: _filter == 'verify',
                  onSelected: (_) => setState(() => _filter = 'verify'),
                ),
                FilterChip(
                  label: const Text('Nur Favoriten'),
                  selected: _showOnlyFavorites,
                  onSelected: (value) => setState(() => _showOnlyFavorites = value),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('${matches.length} Rezeptvorschläge', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            if (_recipes.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: Text('Lege zuerst eigene Rezepte im Reiter „Rezepte“ an.')),
              )
            else if (matches.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: Text('Keine Rezepte für diesen Filter.')),
              )
            else
              ...matches.map(_recipeCard),
          ],
        ),
      ),
    );
  }
}
