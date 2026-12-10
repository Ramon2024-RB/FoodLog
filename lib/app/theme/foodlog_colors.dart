import 'package:material_ui/material_ui.dart';

/// Radien der Gestaltung „Frische Küche“.
abstract final class FoodLogRadius {
  /// Icon-Kacheln, Mini-Bilder.
  static const double s = 10;

  /// Rezeptbilder in Listen.
  static const double thumb = 14;

  /// Karten, Gruppen, Kopfbild.
  static const double m = 20;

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
    background: Color(0xFFF3F6EF),
    surface: Color(0xFFFDFEFB),
    surfaceRaised: Color(0xFFFFFFFF),
    ink: Color(0xFF17261C),
    inkSecondary: Color(0xFF55645A),
    primary: Color(0xFF1E7A47),
    onPrimary: Color(0xFFFFFFFF),
    primarySoft: Color(0xFFDDF0E2),
    onPrimarySoft: Color(0xFF166038),
    fresh: Color(0xFF4FBF7F),
    leaf: Color(0xFFC8F5D6),
    warning: Color(0xFF9A4A00),
    warningSoft: Color(0xFFFCEBD7),
    error: Color(0xFFB3261E),
    onError: Color(0xFFFFFFFF),
    errorSoft: Color(0xFFFBE1DE),
    line: Color(0xFFDDE4DA),
    scrim: Color(0x6617261C),
    snackBarBackground: Color(0xFF17261C),
    snackBarText: Color(0xFFF3F6EF),
    snackBarAction: Color(0xFF9FE3B8),
    shadowCard: [
      BoxShadow(color: Color(0x1217261C), blurRadius: 10, offset: Offset(0, 2)),
    ],
    // Weich auslaufend, damit unter der Tab-Leiste keine harte Kante am
    // Bildschirmrand entsteht.
    shadowFloating: [
      BoxShadow(color: Color(0x1A000000), blurRadius: 16, offset: Offset(0, 2)),
    ],
    isDark: false,
  );

  static const FoodLogColors dark = FoodLogColors(
    background: Color(0xFF0F1612),
    surface: Color(0xFF18211B),
    surfaceRaised: Color(0xFF1F2A23),
    ink: Color(0xFFE5EEE7),
    inkSecondary: Color(0xFFA0B2A6),
    primary: Color(0xFF6FD49A),
    onPrimary: Color(0xFF06210F),
    primarySoft: Color(0xFF1D3A28),
    onPrimarySoft: Color(0xFF9FE3B8),
    fresh: Color(0xFF4FBF7F),
    leaf: Color(0xFF9FE3B8),
    warning: Color(0xFFFFB86B),
    warningSoft: Color(0xFF3A2A14),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690005),
    errorSoft: Color(0xFF3B1D1A),
    line: Color(0xFF2A352E),
    scrim: Color(0x99000000),
    snackBarBackground: Color(0xFFE5EEE7),
    snackBarText: Color(0xFF0F1612),
    snackBarAction: Color(0xFF1E7A47),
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
