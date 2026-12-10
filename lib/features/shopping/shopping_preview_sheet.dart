import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/foodlog_colors.dart';
import '../../domain/departments.dart';
import '../../widgets/editor_sheet.dart';
import '../../widgets/feedback.dart';
import '../../widgets/surface_group.dart';

/// Eine Zeile der Vorschau „Auf die Einkaufsliste“.
class PreviewLine<T> {
  PreviewLine({
    required this.name,
    required this.quantityText,
    required this.department,
    required this.value,
    this.subtitle,
    this.selected = true,
  });

  final String name;
  final String quantityText;
  final Department department;

  /// Zugehöriger Bedarf, der beim Hinzufügen übergeben wird.
  final T value;
  final String? subtitle;
  bool selected;
}

/// Vorschau mit Haken je Zeile, gruppiert nach Abteilung. [onAdd] speichert
/// die gewählten Zeilen. Liefert die Anzahl der übernommenen Zeilen oder
/// `null`, wenn abgebrochen wurde.
Future<int?> showShoppingPreview<T>(
  BuildContext context, {
  required String title,
  required List<PreviewLine<T>> lines,
  required void Function(List<T> selected) onAdd,
  Widget? header,
}) async {
  var count = 0;
  final saved = await showEditorSheet(
    context,
    builder: (_) => _PreviewSheet<T>(
      title: title,
      lines: lines,
      header: header,
      onAdd: (selected) {
        onAdd(selected);
        count = selected.length;
      },
    ),
  );
  return saved ? count : null;
}

class _PreviewSheet<T> extends StatefulWidget {
  const _PreviewSheet({
    required this.title,
    required this.lines,
    required this.onAdd,
    required this.header,
  });

  final String title;
  final List<PreviewLine<T>> lines;
  final void Function(List<T> selected) onAdd;
  final Widget? header;

  @override
  State<_PreviewSheet<T>> createState() => _PreviewSheetState<T>();
}

class _PreviewSheetState<T> extends State<_PreviewSheet<T>> {
  List<PreviewLine<T>> get _selected =>
      widget.lines.where((line) => line.selected).toList();

  Future<bool> _save() async {
    try {
      widget.onAdd([for (final line in _selected) line.value]);
      return true;
    } on Object catch (error) {
      if (mounted) showFailure(context, saveFailedText, error: error);
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = _selected.length;
    return EditorSheet(
      title: widget.title,
      saveLabel: 'Hinzufügen ($count)',
      canSave: count > 0,
      onSave: _save,
      children: [
        ?widget.header,
        if (widget.lines.isEmpty)
          const GroupFooter('Keine Zutaten in diesem Zeitraum.'),
        for (final department in Department.values)
          if (widget.lines.any((line) => line.department == department)) ...[
            GroupSectionTitle(title: department.label),
            SurfaceGroup(
              children: [
                for (final line in widget.lines.where(
                  (line) => line.department == department,
                ))
                  CheckRow(
                    title: line.name,
                    value: line.quantityText,
                    subtitle: line.subtitle,
                    checked: line.selected,
                    onChanged: (value) => setState(() => line.selected = value),
                  ),
              ],
            ),
          ],
      ],
    );
  }
}

/// Zeile mit Haken-Kreis links (Tap-Fläche 44), Titel, Untertitel und
/// Menge rechts.
class CheckRow extends StatelessWidget {
  const CheckRow({
    super.key,
    required this.title,
    required this.checked,
    required this.onChanged,
    this.value,
    this.subtitle,
    this.subtitleColor,
  });

  final String title;
  final String? value;
  final String? subtitle;
  final Color? subtitleColor;
  final bool checked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    return Semantics(
      checked: checked,
      child: GroupRow(
        title: title,
        value: value == null || value!.isEmpty ? null : value,
        subtitle: subtitle,
        subtitleColor: subtitleColor,
        showChevron: false,
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(!checked);
        },
        leading: ExcludeSemantics(
          child: SizedBox(
            width: 32,
            child: Icon(
              checked
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: checked ? colors.primary : colors.inkSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
