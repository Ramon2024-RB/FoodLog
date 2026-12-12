import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme/foodlog_colors.dart';
import 'dialogs.dart';
import 'keyboard_done_bar.dart';
import 'nav_bar.dart';

/// Öffnet ein Editor-Sheet in voller Höhe. Liefert `true`, wenn
/// gespeichert wurde.
Future<bool> showEditorSheet(
  BuildContext context, {
  required WidgetBuilder builder,
}) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    // Herunterziehen übernimmt der Kopf des Sheets selbst, damit bei
    // Änderungen vorher nachgefragt werden kann.
    enableDrag: false,
    builder: builder,
  );
  return saved ?? false;
}

/// Editor-Sheet: Kopf mit „Abbrechen“, Titel und „Speichern“; darunter
/// scrollbarer Inhalt.
///
/// Mit Änderungen fragen „Abbrechen“, Herunterziehen und Tippen daneben
/// nach („Änderungen verwerfen?“). Ohne Änderungen schließt das Sheet
/// sofort.
class EditorSheet extends StatefulWidget {
  const EditorSheet({
    super.key,
    required this.title,
    required this.children,
    required this.onSave,
    this.saveLabel = 'Speichern',
    this.canSave = true,
    this.hasChanges = false,
    this.bottom,
    this.controller,
  });

  final String title;
  final List<Widget> children;

  /// Speichert und liefert `true`, wenn das Sheet schließen soll.
  final Future<bool> Function() onSave;
  final String saveLabel;
  final bool canSave;
  final bool hasChanges;

  /// Fester Bereich unter dem Inhalt (z. B. ein Primär-Button).
  final Widget? bottom;
  final ScrollController? controller;

  @override
  State<EditorSheet> createState() => _EditorSheetState();
}

class _EditorSheetState extends State<EditorSheet> {
  bool _saving = false;
  double _dragOffset = 0;

  Future<void> _close() async {
    if (widget.hasChanges && !await _confirmDiscard()) {
      return;
    }
    if (mounted) {
      Navigator.of(context).pop(false);
    }
  }

  Future<bool> _confirmDiscard() {
    return confirmDialog(
      context,
      title: 'Änderungen verwerfen?',
      cancelLabel: 'Weiter bearbeiten',
      confirmLabel: 'Verwerfen',
      destructive: true,
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final close = await widget.onSave();
      if (close && mounted) {
        HapticFeedback.lightImpact();
        Navigator.of(context).pop(true);
        return;
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _header(ThemeData theme, {required double maxActionWidth}) {
    final actionConstraints = BoxConstraints(maxWidth: maxActionWidth);
    return Row(
      children: [
        const SizedBox(width: 4),
        ConstrainedBox(
          constraints: actionConstraints,
          child: NavTextAction(
            label: 'Abbrechen',
            onPressed: _saving ? null : _close,
          ),
        ),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              widget.title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleLarge,
            ),
          ),
        ),
        if (_saving)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        else
          ConstrainedBox(
            constraints: actionConstraints,
            child: NavTextAction(
              label: widget.saveLabel,
              emphasized: true,
              onPressed: widget.canSave ? _save : null,
            ),
          ),
        const SizedBox(width: 4),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);

    return PopScope(
      canPop: !widget.hasChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: FractionallySizedBox(
        heightFactor: 0.97,
        child: ScaffoldMessenger(
          child: Scaffold(
            backgroundColor: colors.surfaceRaised,
            body: Column(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onVerticalDragUpdate: (details) =>
                      _dragOffset += details.delta.dy,
                  onVerticalDragEnd: (details) {
                    final pulled =
                        _dragOffset > 60 ||
                        (details.primaryVelocity ?? 0) > 400;
                    _dragOffset = 0;
                    if (pulled) _close();
                  },
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: navBarMaxTextScale,
                    child: Column(
                      children: [
                        const SizedBox(height: 8),
                        ExcludeSemantics(
                          child: Container(
                            width: 36,
                            height: 5,
                            decoration: BoxDecoration(
                              color: colors.line,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                        SizedBox(
                          height: 52,
                          child: LayoutBuilder(
                            builder: (context, constraints) => _header(
                              theme,
                              // Jede Aktion höchstens 30 % der Breite: Bei
                              // großer Schrift verkleinern sich die Aktionen,
                              // der Titel kürzt sich mit „…“.
                              maxActionWidth: constraints.maxWidth * 0.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: widget.controller,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.only(
                      bottom: MediaQuery.viewInsetsOf(context).bottom + 32,
                    ),
                    children: widget.children,
                  ),
                ),
                ?widget.bottom,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Eingabefeld in einer Gruppen-Karte (ohne Rahmen, mit Floating Label).
class GroupTextField extends StatelessWidget {
  const GroupTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.onChanged,
    this.keyboardType,
    this.textInputAction,
    this.autofocus = false,
    this.maxLines = 1,
    this.minLines,
    this.textCapitalization = TextCapitalization.sentences,
    this.focusNode,
    this.nextFocus,
    this.onSubmitted,
    this.errorText,
    this.style,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final ValueChanged<String>? onChanged;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool autofocus;
  final int? maxLines;
  final int? minLines;
  final TextCapitalization textCapitalization;
  final FocusNode? focusNode;

  /// Folgefeld: Die Eingabetaste zeigt „Weiter“ und springt dorthin. Ohne
  /// Folgefeld zeigt ein einzeiliges Feld „Fertig“ und schließt die Tastatur.
  final FocusNode? nextFocus;
  final ValueChanged<String>? onSubmitted;
  final String? errorText;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    // Ziffernblöcke haben keine Eingabetaste: „Fertig“ steht dann in einer
    // Leiste über der Tastatur.
    final doneBar = KeyboardDoneBar.needsDoneBar(keyboardType);
    return KeyboardDoneBar(
      focusNode: focusNode,
      enabled: doneBar,
      builder: (context, node) => _field(context, node, doneBar: doneBar),
    );
  }

  Widget _field(BuildContext context, FocusNode node, {required bool doneBar}) {
    return TextField(
      controller: controller,
      focusNode: node,
      scrollPadding: doneBar
          ? KeyboardDoneBar.scrollPadding
          : const EdgeInsets.all(20),
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      autofocus: autofocus,
      keyboardType: keyboardType,
      textInputAction:
          textInputAction ??
          (nextFocus != null
              ? TextInputAction.next
              : maxLines == 1
              ? TextInputAction.done
              : null),
      onEditingComplete: nextFocus?.requestFocus,
      maxLines: maxLines,
      minLines: minLines,
      textCapitalization: textCapitalization,
      style: style ?? Theme.of(context).textTheme.bodyLarge,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        errorText: errorText,
        floatingLabelBehavior: hint == null
            ? FloatingLabelBehavior.auto
            : FloatingLabelBehavior.always,
      ),
    );
  }
}
