import 'package:material_ui/material_ui.dart';

/// Größte Schriftskalierung in Navigationsleisten. Größere Schrift würde
/// die Leiste sprengen; der Inhalt darunter skaliert weiterhin frei.
const double navBarMaxTextScale = 1.3;

/// [AppBar] mit begrenzter Schriftskalierung.
class ClampedAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ClampedAppBar({super.key, required this.appBar});

  final AppBar appBar;

  @override
  Size get preferredSize => appBar.preferredSize;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: navBarMaxTextScale,
      child: appBar,
    );
  }
}

/// Text-Aktion in einer Navigationsleiste, z. B. „Bearbeiten“ oder
/// „Speichern“: einzeilig, verkleinert sich bei Platzmangel.
class NavTextAction extends StatelessWidget {
  const NavTextAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.emphasized = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.labelLarge;

    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        textStyle: base?.copyWith(
          fontWeight: emphasized ? FontWeight.w700 : FontWeight.w600,
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, maxLines: 1, softWrap: false),
      ),
    );
  }
}

/// Einzeiliger großer Titel, der bei großer Schrift verkleinert statt
/// mitten im Wort zu trennen.
class LargeTitleText extends StatelessWidget {
  const LargeTitleText(this.title, {super.key, this.style});

  final String title;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          maxLines: 1,
          softWrap: false,
          style: style ?? Theme.of(context).textTheme.headlineLarge,
        ),
      ),
    );
  }
}
