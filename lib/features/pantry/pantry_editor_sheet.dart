import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../app/theme/foodlog_colors.dart';
import '../../data/models/pantry_item.dart';
import '../../domain/departments.dart';
import '../../domain/german_dates.dart';
import '../../domain/quantity.dart';
import '../../domain/shelf_life.dart';
import '../../domain/units.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/editor_sheet.dart';
import '../../widgets/feedback.dart';
import '../../widgets/keyboard.dart';
import '../../widgets/segmented_choice.dart';
import '../../widgets/surface_group.dart';
import '../common/stores.dart';

/// Lagerorte zur Auswahl.
const List<String> pantryLocations = [
  'Kühlschrank',
  'Gefrierschrank',
  'Vorratsschrank',
  'Sonstiges',
];

/// Öffnet den Vorratseintrag („Vorrat hinzufügen“ / „Vorrat bearbeiten“).
/// Liefert `true`, wenn gespeichert wurde.
Future<bool> showPantryEditor(
  BuildContext context, {
  required Stores stores,
  PantryItem? item,
  bool staple = false,
}) {
  return showEditorSheet(
    context,
    builder: (_) =>
        _PantryEditorSheet(stores: stores, existing: item, staple: staple),
  );
}

double? _parseQuantity(String text) => Quantities.parseNumber(text);

class _PantryEditorSheet extends StatefulWidget {
  const _PantryEditorSheet({
    required this.stores,
    required this.existing,
    required this.staple,
  });

  final Stores stores;
  final PantryItem? existing;
  final bool staple;

  @override
  State<_PantryEditorSheet> createState() => _PantryEditorSheetState();
}

class _PantryEditorSheetState extends State<_PantryEditorSheet> {
  late final TextEditingController _name;
  late final TextEditingController _quantity;
  final FocusNode _quantityFocus = FocusNode();
  late String _unit;
  late Department _department;
  late String _location;
  late DateKind _dateKind;
  late bool _staple;
  DateTime? _date;
  bool _hasChanges = false;

  // Bei neuen Artikeln folgen Abteilung, Haltbarkeit und Lagerort dem
  // Namen, bis sie von Hand gewählt wurden.
  bool _departmentChosen = false;
  bool _dateKindChosen = false;
  bool _locationChosen = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _name = TextEditingController(text: existing?.name ?? '');
    _quantity = TextEditingController(
      text: existing == null ? '1' : Quantities.formatNumber(existing.quantity),
    );
    _unit = Units.selectionFor(existing?.unit);
    _department = existing?.department ?? Department.other;
    _location = pantryLocations.contains(existing?.location)
        ? existing!.location
        : _department.suggestedLocation;
    _dateKind = existing?.dateKind ?? _department.suggestedDateKind;
    _date = existing?.expiryDate;
    _staple = existing?.staple ?? widget.staple;
    _departmentChosen = existing != null;
    _dateKindChosen = existing != null;
    _locationChosen = existing != null;
  }

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _quantityFocus.dispose();
    super.dispose();
  }

  double? get _quantityValue => _parseQuantity(_quantity.text);

  bool get _quantityValid {
    final value = _quantityValue;
    if (value == null || !Quantities.isValidQuantity(value)) return false;
    // Grundvorrat darf mit 0 („aufgebraucht“) stehen.
    return _staple ? value >= 0 : value > 0;
  }

  bool get _canSave => _name.text.trim().isNotEmpty && _quantityValid;

  void _changed() => setState(() => _hasChanges = true);

  void _nameChanged(String name) {
    _hasChanges = true;
    if (!_departmentChosen) {
      _department = widget.stores.shopping.suggestDepartment(name);
      if (!_dateKindChosen) _dateKind = _department.suggestedDateKind;
      if (!_locationChosen) _location = _department.suggestedLocation;
    }
    setState(() {});
  }

  Future<void> _chooseDate() async {
    dismissKeyboard();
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
    setState(() {
      _date = ShelfLife.dateOnly(result);
      _hasChanges = true;
    });
  }

  Future<void> _chooseUnit() async {
    final unit = await showOptionsSheet<String>(
      context,
      title: 'Einheit',
      options: [
        for (final unit in Units.choicesFor(_unit))
          SheetOption(value: unit, label: unit, selected: unit == _unit),
      ],
    );
    if (unit != null) {
      setState(() {
        _unit = unit;
        _hasChanges = true;
      });
    }
  }

  Future<void> _chooseDepartment() async {
    final department = await showOptionsSheet<Department>(
      context,
      title: 'Abteilung',
      options: [
        for (final department in Department.values)
          SheetOption(
            value: department,
            label: department.label,
            selected: department == _department,
          ),
      ],
    );
    if (department != null) {
      setState(() {
        _department = department;
        _departmentChosen = true;
        if (!_dateKindChosen) _dateKind = department.suggestedDateKind;
        if (!_locationChosen) _location = department.suggestedLocation;
        _hasChanges = true;
      });
    }
  }

  Future<void> _chooseLocation() async {
    final location = await showOptionsSheet<String>(
      context,
      title: 'Lagerort',
      options: [
        for (final location in pantryLocations)
          SheetOption(
            value: location,
            label: location,
            selected: location == _location,
          ),
      ],
    );
    if (location != null) {
      setState(() {
        _location = location;
        _locationChosen = true;
        _hasChanges = true;
      });
    }
  }

  Future<bool> _save() async {
    final existing = widget.existing;
    final now = DateTime.now();
    final quantity = _quantityValue!;
    final item = PantryItem(
      id: existing?.id ?? const Uuid().v4(),
      name: _name.text.trim(),
      quantity: quantity,
      unit: _unit,
      department: _department,
      location: _location,
      note: existing?.note ?? '',
      dateKind: _dateKind,
      expiryDate: _dateKind == DateKind.none ? null : _date,
      staple: _staple,
      restockQuantity: existing?.restockQuantity ?? quantity,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    try {
      widget.stores.pantry.save(item);
      return true;
    } on Object catch (error) {
      if (mounted) {
        showFailure(
          context,
          saveFailedFor('Der Vorrat', form: true),
          error: error,
        );
      }
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final quantity = _quantityValue;
    final quantityError = _quantity.text.trim().isEmpty || _quantityValid
        ? null
        : quantity != null && quantity > Quantities.maxQuantity
        ? Quantities.tooLargeMessage
        : (_staple
              ? 'Bitte eine Menge ab 0 eingeben'
              : 'Bitte eine Menge über 0 eingeben');

    return EditorSheet(
      title: widget.existing == null
          ? 'Vorrat hinzufügen'
          : 'Vorrat bearbeiten',
      canSave: _canSave,
      hasChanges: _hasChanges,
      onSave: _save,
      children: [
        const SizedBox(height: 8),
        SurfaceGroup(
          dividerIndent: 16,
          children: [
            GroupTextField(
              controller: _name,
              label: 'Name',
              hint: 'z. B. Milch, Tomaten, Nudeln',
              autofocus: widget.existing == null,
              nextFocus: _quantityFocus,
              onChanged: _nameChanged,
            ),
            GroupTextField(
              controller: _quantity,
              focusNode: _quantityFocus,
              label: 'Menge',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              errorText: quantityError,
              onChanged: (_) => _changed(),
            ),
            GroupRow(
              title: 'Einheit',
              value: _unit,
              onTap: _chooseUnit,
              minHeight: 52,
            ),
          ],
        ),
        const GroupSectionTitle(title: 'Haltbarkeit'),
        SurfaceGroup(
          dividerIndent: 16,
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: SegmentedChoice<DateKind>(
                options: [
                  for (final kind in DateKind.choiceOrder)
                    SegmentedChoiceOption(value: kind, label: kind.shortLabel),
                ],
                selected: _dateKind,
                onChanged: (kind) => setState(() {
                  _dateKind = kind;
                  _dateKindChosen = true;
                  _hasChanges = true;
                }),
              ),
            ),
            if (_dateKind != DateKind.none)
              GroupRow(
                icon: Icons.event_rounded,
                title: _dateKind.label,
                value: _date == null
                    ? 'Datum wählen'
                    : GermanDates.numericWithYear(_date!),
                onTap: _chooseDate,
                trailing: _date == null
                    ? null
                    : IconButton(
                        tooltip: 'Datum entfernen',
                        onPressed: () => setState(() {
                          _date = null;
                          _hasChanges = true;
                        }),
                        icon: Icon(
                          Icons.close_rounded,
                          color: colors.inkSecondary,
                        ),
                      ),
                showChevron: _date == null,
                minHeight: 52,
              ),
          ],
        ),
        GroupFooter(switch (_dateKind) {
          DateKind.useBy =>
            'Für leicht verderbliche Lebensmittel wie Hackfleisch oder '
                'Fisch. Nach Ablauf nicht mehr essen.',
          DateKind.bestBefore =>
            'Nach Ablauf oft noch genießbar. Aussehen, Geruch und Geschmack '
                'prüfen.',
          DateKind.none => 'Ohne Datum gibt es keine Erinnerung.',
        }),
        const GroupSectionTitle(title: 'Ablage'),
        SurfaceGroup(
          dividerIndent: 16,
          children: [
            GroupRow(
              title: 'Abteilung',
              value: _department.label,
              onTap: _chooseDepartment,
              minHeight: 52,
            ),
            GroupRow(
              title: 'Lagerort',
              value: _location,
              onTap: _chooseLocation,
              minHeight: 52,
            ),
            MergeSemantics(
              child: SwitchListTile(
                value: _staple,
                onChanged: (value) => setState(() {
                  _staple = value;
                  _hasChanges = true;
                }),
                title: const Text('Immer im Haus'),
              ),
            ),
          ],
        ),
        const GroupFooter(
          'Fehlt der Artikel, setzt FoodLog ihn auf die Einkaufsliste.',
        ),
      ],
    );
  }
}
