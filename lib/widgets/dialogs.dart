import 'package:material_ui/material_ui.dart';

import '../app/theme/foodlog_colors.dart';
import 'buttons.dart';
import 'keyboard.dart';

/// Rückfrage mit „Abbrechen“ und Bestätigung. Liefert `true` bei
/// Bestätigung.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  required String confirmLabel,
  String cancelLabel = 'Abbrechen',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          style: destructive ? destructiveButtonStyle(dialogContext) : null,
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Eintrag in einem Auswahl-Sheet.
class SheetOption<T> {
  const SheetOption({
    required this.value,
    required this.label,
    this.icon,
    this.subtitle,
    this.selected = false,
    this.destructive = false,
  });

  final T value;
  final String label;
  final IconData? icon;
  final String? subtitle;
  final bool selected;

  /// Rot dargestellt; steht immer am Ende.
  final bool destructive;
}

/// Auswahl-Sheet (Aktionen, Abteilung, Verschieben): Titel `headlineSmall`,
/// Zeilen 56, gewählte Option mit Haken, destruktive Aktion zuletzt in Rot.
Future<T?> showOptionsSheet<T>(
  BuildContext context, {
  required String title,
  required List<SheetOption<T>> options,
}) {
  dismissKeyboard();
  final ordered = [
    ...options.where((option) => !option.destructive),
    ...options.where((option) => option.destructive),
  ];
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      final colors = FoodLogColors.of(sheetContext);
      final theme = Theme.of(sheetContext);
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8,
        ),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(sheetContext).bottom + 12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Semantics(
                  header: true,
                  child: Text(title, style: theme.textTheme.headlineSmall),
                ),
              ),
              for (final option in ordered)
                Semantics(
                  selected: option.selected,
                  child: ListTile(
                    minTileHeight: 56,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                    leading: option.icon == null
                        ? null
                        : Icon(
                            option.icon,
                            color: option.destructive
                                ? colors.error
                                : colors.primary,
                          ),
                    title: Text(
                      option.label,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: option.destructive ? colors.error : colors.ink,
                        fontWeight: option.selected ? FontWeight.w700 : null,
                      ),
                    ),
                    subtitle: option.subtitle == null
                        ? null
                        : Text(option.subtitle!),
                    trailing: option.selected
                        ? Icon(Icons.check_rounded, color: colors.primary)
                        : null,
                    onTap: () => Navigator.pop(sheetContext, option.value),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// Dialog mit einem Textfeld, z. B. „Neuer Ordner“. Liefert den Text oder
/// `null` bei „Abbrechen“.
Future<String?> textInputDialog(
  BuildContext context, {
  required String title,
  required String label,
  required String confirmLabel,
  String initialValue = '',
  String? hint,
  List<String> suggestions = const [],
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _TextInputDialog(
      title: title,
      label: label,
      confirmLabel: confirmLabel,
      initialValue: initialValue,
      hint: hint,
      suggestions: suggestions,
    ),
  );
}

class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog({
    required this.title,
    required this.label,
    required this.confirmLabel,
    required this.initialValue,
    required this.hint,
    required this.suggestions,
  });

  final String title;
  final String label;
  final String confirmLabel;
  final String initialValue;
  final String? hint;
  final List<String> suggestions;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            decoration: BoxDecoration(
              color: colors.background,
              borderRadius: BorderRadius.circular(14),
            ),
            child: TextField(
              controller: _controller,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: widget.label,
                hintText: widget.hint,
              ),
            ),
          ),
          if (widget.suggestions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final suggestion in widget.suggestions)
                  ActionChip(
                    label: Text(suggestion),
                    onPressed: () => setState(() {
                      _controller.text = suggestion;
                      _controller.selection = TextSelection.collapsed(
                        offset: suggestion.length,
                      );
                    }),
                  ),
              ],
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: _controller.text.trim().isEmpty ? null : _submit,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
