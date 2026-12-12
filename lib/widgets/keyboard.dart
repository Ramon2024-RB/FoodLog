import 'package:material_ui/material_ui.dart';

/// Schließt die Tastatur, indem das fokussierte Feld den Fokus abgibt.
///
/// Vor dem Öffnen von Auswahl-Sheets, Menüs und Datumswählern aufrufen: Sonst
/// bekommt das Feld beim Schließen den Fokus zurück und die Tastatur geht
/// wieder auf.
void dismissKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

/// Tastaturverhalten für die ganze App: Tippen außerhalb eines Textfelds
/// schließt die Tastatur.
///
/// Flutter lässt auf iPhone und Android den Fokus bei Taps daneben stehen.
/// Hier wird die Standardaktion dafür ersetzt; Taps auf Buttons und Zeilen
/// lösen trotzdem ganz normal aus. Felder mit eigenem `onTapOutside`
/// behalten ihr Verhalten.
class KeyboardDismissal extends StatelessWidget {
  const KeyboardDismissal({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Actions(
      actions: {
        EditableTextTapOutsideIntent:
            CallbackAction<EditableTextTapOutsideIntent>(
              onInvoke: (intent) {
                intent.focusNode.unfocus();
                return null;
              },
            ),
      },
      child: child,
    );
  }
}

/// Scrollverhalten der App: Ziehen in Listen und Formularen schließt die
/// Tastatur (wie in iOS-Apps üblich).
class FoodLogScrollBehavior extends MaterialScrollBehavior {
  const FoodLogScrollBehavior();

  @override
  ScrollViewKeyboardDismissBehavior getKeyboardDismissBehavior(
    BuildContext context,
  ) => ScrollViewKeyboardDismissBehavior.onDrag;
}
