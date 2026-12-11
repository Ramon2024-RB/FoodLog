import 'package:material_ui/material_ui.dart';

/// Radien der Gestaltung „Holzbrett“.
abstract final class FoodLogRadius {
  /// Icon-Kacheln, Mini-Bilder.
  static const double s = 10;

  /// Tageszeit-Kacheln 44 auf „Heute“.
  static const double tile = 12;

  /// Rezeptbilder in Listen.
  static const double thumb = 14;

  /// Karten, Gruppen, Kopfbild.
  static const double m = 20;

  /// Hero-Karte und Willkommenskarte auf „Heute“.
  static const double xl = 24;

  /// Dialoge, Sheets oben.
  static const double l = 28;

  /// Buttons, Chips, Suchfeld, Tab-Leiste, Badges.
  static const double pill = 999;
}

/// Farb- und Schatten-Tokens, die das [ColorScheme] nicht abdeckt.
@immutable
class FoodLogColors extends ThemeExtension<FoodLogColors> {
  const FoodLogColors({
    required this.background,
    required this.surface,
    required this.surfaceRaised,
    required this.ink,
    required this.inkSecondary,
    required this.primary,
    required this.onPrimary,
    required this.primarySoft,
    required this.onPrimarySoft,
    required this.herb,
    required this.onHerb,
    required this.herbSoft,
    required this.fresh,
    required this.leaf,
    required this.warning,
    required this.warningSoft,
    required this.error,
    required this.onError,
    required this.errorSoft,
    required this.line,
    required this.scrim,
    required this.snackBarBackground,
    required this.snackBarText,
    required this.snackBarAction,
    required this.shadowCard,
    required this.shadowFloating,
    required this.isDark,
  });

  static const FoodLogColors light = FoodLogColors(
    background: Color(0xFFF7F1E8),
    surface: Color(0xFFFFFCF7),
    surfaceRaised: Color(0xFFFFFFFF),
    ink: Color(0xFF2B1F17),
    inkSecondary: Color(0xFF6E5B4D),
    primary: Color(0xFF9C4A17),
    onPrimary: Color(0xFFFFFFFF),
    primarySoft: Color(0xFFF6E3D3),
    onPrimarySoft: Color(0xFF7A3810),
    herb: Color(0xFF2A6E38),
    onHerb: Color(0xFFFFFFFF),
    herbSoft: Color(0xFFE3F0DC),
    fresh: Color(0xFF4FA83D),
    leaf: Color(0xFFCDEBC0),
    warning: Color(0xFF8C5A00),
    warningSoft: Color(0xFFFBEBC8),
    error: Color(0xFFB3261E),
    onError: Color(0xFFFFFFFF),
    errorSoft: Color(0xFFFBE1DE),
    line: Color(0xFFE8DDD0),
    scrim: Color(0x662B1F17),
    snackBarBackground: Color(0xFF2B1F17),
    snackBarText: Color(0xFFF7F1E8),
    snackBarAction: Color(0xFFFFD2AE),
    shadowCard: [
      BoxShadow(color: Color(0x142B1F17), blurRadius: 10, offset: Offset(0, 2)),
    ],
    // Weich auslaufend, damit unter der Tab-Leiste keine harte Kante am
    // Bildschirmrand entsteht.
    shadowFloating: [
      BoxShadow(color: Color(0x1A000000), blurRadius: 16, offset: Offset(0, 2)),
    ],
    isDark: false,
  );

  static const FoodLogColors dark = FoodLogColors(
    background: Color(0xFF1A1411),
    surface: Color(0xFF261E19),
    surfaceRaised: Color(0xFF30261F),
    ink: Color(0xFFF5ECE3),
    inkSecondary: Color(0xFFBFAE9F),
    primary: Color(0xFFF0A46B),
    onPrimary: Color(0xFF3A1A06),
    primarySoft: Color(0xFF4A2E1C),
    onPrimarySoft: Color(0xFFFFD2AE),
    herb: Color(0xFF8FD49B),
    onHerb: Color(0xFF0B2611),
    herbSoft: Color(0xFF1F3324),
    fresh: Color(0xFF4FA83D),
    leaf: Color(0xFF8FD49B),
    warning: Color(0xFFFFC46B),
    warningSoft: Color(0xFF3A2C12),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690005),
    errorSoft: Color(0xFF3B1D1A),
    line: Color(0xFF3A2F27),
    scrim: Color(0x99000000),
    snackBarBackground: Color(0xFFF5ECE3),
    snackBarText: Color(0xFF1A1411),
    snackBarAction: Color(0xFF9C4A17),
    shadowCard: [],
    shadowFloating: [
      BoxShadow(color: Color(0x80000000), blurRadius: 16, offset: Offset(0, 2)),
    ],
    isDark: true,
  );

  final Color background;
  final Color surface;
  final Color surfaceRaised;
  final Color ink;
  final Color inkSecondary;
  final Color primary;
  final Color onPrimary;
  final Color primarySoft;
  final Color onPrimarySoft;

  /// Kräutergrün für „erledigt“ bzw. „vorhanden“ (Haken, „vorrätig“,
  /// „Alles da“, „Gekocht“). Nie für Bedienelemente.
  final Color herb;

  /// Text und Icons auf gefülltem [herb].
  final Color onHerb;

  /// Hinterlegung zu [herb], z. B. Kachel „erledigt“.
  final Color herbSoft;

  /// Nur Dekoration (Icon-Verlauf, Blattader), nie Text oder Bedienelement.
  final Color fresh;

  /// Nur Dekoration (Blatt im Icon).
  final Color leaf;
  final Color warning;
  final Color warningSoft;
  final Color error;
  final Color onError;
  final Color errorSoft;
  final Color line;
  final Color scrim;
  final Color snackBarBackground;
  final Color snackBarText;
  final Color snackBarAction;
  final List<BoxShadow> shadowCard;
  final List<BoxShadow> shadowFloating;
  final bool isDark;

  static FoodLogColors of(BuildContext context) {
    return Theme.of(context).extension<FoodLogColors>() ?? light;
  }

  /// Kartenstil: Fläche, Radius 20, leichter Schatten (nur hell).
  BoxDecoration card({double radius = FoodLogRadius.m, Color? color}) {
    return BoxDecoration(
      color: color ?? surface,
      borderRadius: BorderRadius.circular(radius),
      boxShadow: shadowCard,
    );
  }

  @override
  FoodLogColors copyWith() => this;

  @override
  FoodLogColors lerp(FoodLogColors? other, double t) {
    if (other == null) {
      return this;
    }
    return t < 0.5 ? this : other;
  }
}
