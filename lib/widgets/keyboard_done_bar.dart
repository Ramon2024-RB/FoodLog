import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme/foodlog_colors.dart';
import 'nav_bar.dart';

/// Leiste mit „Fertig“ direkt über der Tastatur für Felder, deren Tastatur
/// unter iOS keine Eingabetaste hat (Ziffernblock, Dezimal-Ziffernblock).
///
/// Die Leiste liegt im obersten Overlay der App und folgt den
/// `viewInsets`: Sie erscheint nur, solange das Feld fokussiert und die
/// Tastatur sichtbar ist – auch in Bottom-Sheets. „Fertig“ schließt die
/// Tastatur (auch wenn es ein Folgefeld gibt).
class KeyboardDoneBar extends StatefulWidget {
  const KeyboardDoneBar({
    super.key,
    required this.builder,
    this.focusNode,
    this.enabled = true,
  });

  /// Baut das Feld mit dem [FocusNode], an dem die Leiste hängt.
  final Widget Function(BuildContext context, FocusNode focusNode) builder;

  /// Fokus des Feldes; ohne Angabe wird ein eigener angelegt.
  final FocusNode? focusNode;

  /// Ohne Leiste (z. B. Tastatur mit Eingabetaste) wird nur [builder]
  /// gebaut.
  final bool enabled;

  /// Höhe der Leiste: Tap-Fläche 44 (wie die Werkzeugleiste über der
  /// iOS-Tastatur) plus Trennlinie oben.
  static const double height = buttonHeight + 1;

  /// Höhe des Buttons „Fertig“.
  static const double buttonHeight = 44;

  /// Abstand, den ein Feld beim Einblenden über der Tastatur freihält, damit
  /// die Leiste es nicht verdeckt.
  static const EdgeInsets scrollPadding = EdgeInsets.fromLTRB(
    20,
    20,
    20,
    20 + height,
  );

  /// Ob die Tastatur dieses Typs unter iOS keine Eingabetaste hat.
  static bool needsDoneBar(TextInputType? type) {
    if (type == null) return false;
    if (type.index == TextInputType.phone.index) return true;
    return type.index == TextInputType.number.index && type.signed != true;
  }

  @override
  State<KeyboardDoneBar> createState() => _KeyboardDoneBarState();
}

class _KeyboardDoneBarState extends State<KeyboardDoneBar> {
  FocusNode? _ownNode;
  OverlayEntry? _entry;

  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _node.addListener(_focusChanged);
  }

  @override
  void didUpdateWidget(KeyboardDoneBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldNode = oldWidget.focusNode ?? _ownNode;
    if (oldNode != _node) {
      oldNode?.removeListener(_focusChanged);
      _node.addListener(_focusChanged);
    }
    if (!widget.enabled) _hide();
  }

  @override
  void dispose() {
    _node.removeListener(_focusChanged);
    _hide();
    _ownNode?.dispose();
    super.dispose();
  }

  void _focusChanged() {
    if (!mounted) return;
    if (_node.hasFocus && widget.enabled) {
      _show();
    } else {
      _hide();
    }
  }

  void _show() {
    if (_entry != null || !mounted) return;
    // Nie mitten im Aufbau einfügen.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _focusChanged());
      return;
    }
    final entry = OverlayEntry(
      builder: (context) => _PositionedBar(onDone: _node.unfocus),
    );
    _entry = entry;
    Overlay.of(context, rootOverlay: true).insert(entry);
  }

  void _hide() {
    _entry?.remove();
    _entry?.dispose();
    _entry = null;
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _node);
}

/// Die Leiste an der Oberkante der Tastatur; ohne Tastatur unsichtbar.
class _PositionedBar extends StatelessWidget {
  const _PositionedBar({required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return Positioned(
      left: 0,
      right: 0,
      bottom: inset,
      child: inset <= 0 ? const SizedBox.shrink() : _DoneBar(onDone: onDone),
    );
  }
}

class _DoneBar extends StatelessWidget {
  const _DoneBar({required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);

    final bar = MediaQuery.withClampedTextScaling(
      maxScaleFactor: navBarMaxTextScale,
      // Zählt zum Textfeld: Tippen auf die Leiste schließt die Tastatur nur
      // über „Fertig“.
      child: TextFieldTapRegion(
        child: Material(
          key: const ValueKey('keyboard-done-bar'),
          color: colors.background,
          child: Container(
            height: KeyboardDoneBar.height,
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: colors.line)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.centerRight,
            child: Semantics(
              button: true,
              label: 'Fertig',
              hint: 'Tastatur schließen',
              excludeSemantics: true,
              child: TextButton(
                onPressed: onDone,
                style: TextButton.styleFrom(
                  foregroundColor: colors.primary,
                  minimumSize: const Size(64, KeyboardDoneBar.buttonHeight),
                  textStyle: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: const Text('Fertig', maxLines: 1, softWrap: false),
              ),
            ),
          ),
        ),
      ),
    );

    // Kurz einblenden; bei „Bewegung reduzieren“ sofort da.
    if (MediaQuery.disableAnimationsOf(context)) return bar;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 150),
      builder: (context, opacity, child) =>
          Opacity(opacity: opacity, child: child),
      child: bar,
    );
  }
}
