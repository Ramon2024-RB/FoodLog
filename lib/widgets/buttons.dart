import 'package:material_ui/material_ui.dart';

import '../app/theme/foodlog_colors.dart';

/// Stil für destruktive Bestätigungen („Löschen“, „Verwerfen“, „Ersetzen“).
ButtonStyle destructiveButtonStyle(BuildContext context) {
  final colors = FoodLogColors.of(context);

  return FilledButton.styleFrom(
    backgroundColor: colors.error,
    foregroundColor: colors.onError,
  );
}

/// Stil für Tonal-Buttons (Höhe 44, `primarySoft`, 15/700).
///
/// Mit [compact] ist der Button sichtbar 36 hoch (Innenabstand 12, Icon 18),
/// die Tap-Fläche bleibt 44.
///
/// Der Textstil wird aus dem Theme abgeleitet, damit die Schrift erhalten
/// bleibt (ein eigener Button-Textstil ersetzt den geerbten vollständig).
ButtonStyle tonalButtonStyle(BuildContext context, {bool compact = false}) {
  final colors = FoodLogColors.of(context);

  return FilledButton.styleFrom(
    backgroundColor: colors.primarySoft,
    foregroundColor: colors.onPrimarySoft,
    disabledBackgroundColor: colors.primarySoft.withValues(alpha: 0.5),
    disabledForegroundColor: colors.onPrimarySoft.withValues(alpha: 0.4),
    minimumSize: compact ? const Size(44, 36) : const Size(64, 44),
    padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16),
    iconSize: compact ? 18 : null,
    // Kompakt: sichtbar 36, die Tap-Fläche wird auf mindestens 44 erweitert.
    tapTargetSize: compact ? MaterialTapTargetSize.padded : null,
    textStyle: Theme.of(context).textTheme.labelLarge
        ?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
  );
}

/// Stil für kleine Primär-Buttons (Höhe 44, `primary`, 17/700, Icon 20),
/// z. B. in der Hero-Karte auf „Heute“.
ButtonStyle smallPrimaryButtonStyle(BuildContext context) {
  final colors = FoodLogColors.of(context);

  return FilledButton.styleFrom(
    backgroundColor: colors.primary,
    foregroundColor: colors.onPrimary,
    minimumSize: const Size(64, 44),
    padding: const EdgeInsets.symmetric(horizontal: 18),
    iconSize: 20,
    textStyle: Theme.of(context).textTheme.labelLarge,
  );
}

/// Stil für dezente Text-Buttons (`inkSecondary`, 15/700), z. B.
/// „Ausblenden“.
ButtonStyle subtleTextButtonStyle(BuildContext context) {
  final colors = FoodLogColors.of(context);

  return TextButton.styleFrom(
    foregroundColor: colors.inkSecondary,
    textStyle: Theme.of(context).textTheme.labelLarge
        ?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
  );
}

/// Runder Hinzufügen-Button in der Navigationsleiste: Kreis 36 in
/// `primary`, Tap-Fläche 44.
class RoundAddButton extends StatelessWidget {
  const RoundAddButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);

    return IconButton(
      tooltip: label,
      onPressed: onPressed,
      style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
      icon: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: colors.primary,
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.add_rounded, size: 20, color: colors.onPrimary),
      ),
    );
  }
}

/// Runder Stepper-Knopf (Kreis 36 `primarySoft`, Tap-Fläche 44).
class CircleStepButton extends StatelessWidget {
  const CircleStepButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final enabled = onPressed != null;

    return IconButton(
      tooltip: label,
      onPressed: onPressed,
      style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
      icon: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: enabled
              ? colors.primarySoft
              : colors.primarySoft.withValues(alpha: 0.5),
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 20,
          color: enabled
              ? colors.onPrimarySoft
              : colors.onPrimarySoft.withValues(alpha: 0.4),
        ),
      ),
    );
  }
}
