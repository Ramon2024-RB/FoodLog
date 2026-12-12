import 'package:material_ui/material_ui.dart';

import '../../data/models/shopping_item.dart';
import '../../data/shopping_storage.dart';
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

/// „Artikel bearbeiten“: Name, Menge (leer = ohne Angabe) und Einheit.
Future<bool> showShoppingItemEditor(
  BuildContext context, {
  required ShoppingStorage storage,
  required ShoppingItem item,
}) {
  return showEditorSheet(
    context,
    builder: (_) => _ShoppingItemSheet(storage: storage, item: item),
  );
}

class _ShoppingItemSheet extends StatefulWidget {
  const _ShoppingItemSheet({required this.storage, required this.item});

  final ShoppingStorage storage;
  final ShoppingItem item;

  @override
  State<_ShoppingItemSheet> createState() => _ShoppingItemSheetState();
}

class _ShoppingItemSheetState extends State<_ShoppingItemSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.item.name,
  );
  late final TextEditingController _quantity = TextEditingController(
    text: widget.item.hasQuantity
        ? Quantities.formatNumber(widget.item.quantity)
        : '',
  );
  final FocusNode _quantityFocus = FocusNode();
  late String _unit = Units.selectionFor(widget.item.unit);
  bool _hasChanges = false;

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _quantityFocus.dispose();
    super.dispose();
  }

  double? get _quantityValue {
    final text = _quantity.text.trim();
    if (text.isEmpty) return 0;
    final value = Quantities.parseNumber(text);
    return value == null || !Quantities.isValidQuantity(value) ? null : value;
  }

  String? get _quantityError {
    if (_quantityValue != null) return null;
    final value = Quantities.parseNumber(_quantity.text);
    return value != null && value > Quantities.maxQuantity
        ? Quantities.tooLargeMessage
        : 'Bitte eine Zahl eingeben';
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

  Future<bool> _save() async {
    try {
      widget.storage.update(
        widget.item.id,
        name: _name.text.trim(),
        quantity: _quantityValue!,
        unit: _unit,
      );
      return true;
    } on Object catch (error) {
      if (mounted) {
        showFailure(
          context,
          saveFailedFor('Der Artikel', form: true),
          error: error,
        );
      }
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return EditorSheet(
      title: 'Artikel bearbeiten',
      canSave: _name.text.trim().isNotEmpty && _quantityValue != null,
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
              nextFocus: _quantityFocus,
              onChanged: (_) => setState(() => _hasChanges = true),
            ),
            GroupTextField(
              controller: _quantity,
              focusNode: _quantityFocus,
              label: 'Menge',
              hint: 'ohne Angabe',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              errorText: _quantityError,
              onChanged: (_) => setState(() => _hasChanges = true),
            ),
            GroupRow(
              title: 'Einheit',
              value: _unit,
              onTap: _chooseUnit,
              minHeight: 52,
            ),
          ],
        ),
      ],
    );
  }
}

/// Fragt für frische Ware Datumsart und Datum ab, bevor sie in den Vorrat
/// übernommen wird. Ohne Datum wird keins gespeichert. Liefert `null` bei
/// Abbruch.
Future<Map<String, PurchaseDate>?> askPurchaseDates(
  BuildContext context,
  List<ShoppingItem> items,
) async {
  Map<String, PurchaseDate>? result;
  final saved = await showEditorSheet(
    context,
    builder: (_) =>
        _PurchaseDatesSheet(items: items, onDone: (dates) => result = dates),
  );
  return saved ? result : null;
}

class _PurchaseDatesSheet extends StatefulWidget {
  const _PurchaseDatesSheet({required this.items, required this.onDone});

  final List<ShoppingItem> items;
  final ValueChanged<Map<String, PurchaseDate>> onDone;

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
    dismissKeyboard();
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

  Future<bool> _save() async {
    widget.onDone({
      for (final item in widget.items)
        if (_dates[item.id] != null)
          item.id: PurchaseDate(_kinds[item.id]!, _dates[item.id]),
    });
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return EditorSheet(
      title: 'In den Vorrat übernehmen',
      saveLabel: 'Übernehmen',
      onSave: _save,
      children: [
        const GroupFooter(
          'Für frische Ware kannst du ein Datum eintragen. Ohne Datum wird '
          'keins gespeichert.',
        ),
        for (final item in widget.items) ...[
          GroupSectionTitle(title: item.name),
          SurfaceGroup(
            dividerIndent: 16,
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: SegmentedChoice<DateKind>(
                  options: [
                    for (final kind in DateKind.choiceOrder)
                      if (kind != DateKind.none)
                        SegmentedChoiceOption(
                          value: kind,
                          label: kind.shortLabel,
                        ),
                  ],
                  selected: _kinds[item.id]!,
                  onChanged: (kind) => setState(() => _kinds[item.id] = kind),
                ),
              ),
              GroupRow(
                icon: Icons.event_rounded,
                title: _kinds[item.id]!.label,
                value: _dates[item.id] == null
                    ? 'Datum wählen'
                    : GermanDates.numericWithYear(_dates[item.id]!),
                onTap: () => _pick(item),
                minHeight: 52,
              ),
            ],
          ),
        ],
      ],
    );
  }
}
