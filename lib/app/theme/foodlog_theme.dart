import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'foodlog_colors.dart';

/// Theme der Gestaltung „Holzbrett“ (hell und dunkel).
abstract final class FoodLogTheme {
  static const String fontFamily = 'Nunito';

  static ThemeData light() => _build(FoodLogColors.light);

  static ThemeData dark() => _build(FoodLogColors.dark);

  static TextTheme _textTheme(Color ink) {
    TextStyle style(double size, FontWeight weight, double height) {
      return TextStyle(
        fontFamily: fontFamily,
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: 0,
        color: ink,
      );
    }

    return TextTheme(
      headlineLarge: style(34, FontWeight.w800, 1.15),
      headlineMedium: style(28, FontWeight.w800, 1.15),
      headlineSmall: style(22, FontWeight.w800, 1.2),
      titleLarge: style(17, FontWeight.w700, 1.25),
      titleMedium: style(17, FontWeight.w700, 1.25),
      titleSmall: style(15, FontWeight.w800, 1.25),
      bodyLarge: style(17, FontWeight.w400, 1.35),
      bodyMedium: style(15, FontWeight.w400, 1.35),
      bodySmall: style(13, FontWeight.w400, 1.3),
      labelLarge: style(17, FontWeight.w700, 1.2),
      labelMedium: style(14, FontWeight.w600, 1.25),
      labelSmall: style(12, FontWeight.w800, 1.2),
    );
  }

  static ThemeData _build(FoodLogColors c) {
    final dark = c.isDark;

    final scheme = ColorScheme(
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: c.primary,
      onPrimary: c.onPrimary,
      primaryContainer: c.primarySoft,
      onPrimaryContainer: c.onPrimarySoft,
      secondary: c.warning,
      onSecondary: c.onPrimary,
      secondaryContainer: c.warningSoft,
      onSecondaryContainer: c.warning,
      tertiary: c.herb,
      onTertiary: c.onHerb,
      tertiaryContainer: c.herbSoft,
      onTertiaryContainer: c.herb,
      surface: c.surface,
      onSurface: c.ink,
      onSurfaceVariant: c.inkSecondary,
      surfaceContainerLowest: c.surface,
      surfaceContainerLow: c.surface,
      surfaceContainer: c.surface,
      surfaceContainerHigh: c.surface,
      surfaceContainerHighest: c.surfaceRaised,
      outline: c.inkSecondary,
      outlineVariant: c.line,
      error: c.error,
      onError: c.onError,
      errorContainer: c.errorSoft,
      onErrorContainer: c.error,
      surfaceTint: Colors.transparent,
      scrim: c.scrim,
    );

    final text = _textTheme(c.ink);
    const pill = StadiumBorder();

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
      textTheme: text,
      scaffoldBackgroundColor: c.background,
      canvasColor: c.background,
      dividerColor: c.line,
      extensions: [c],
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.ink,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: text.titleLarge,
        iconTheme: IconThemeData(color: c.primary),
        actionsIconTheme: IconThemeData(color: c.primary),
        systemOverlayStyle: dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FoodLogRadius.m),
        ),
      ),
      dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
      iconTheme: IconThemeData(color: c.primary, size: 24),
      listTileTheme: ListTileThemeData(
        iconColor: c.inkSecondary,
        textColor: c.ink,
        titleTextStyle: text.titleMedium,
        subtitleTextStyle: text.bodyMedium?.copyWith(color: c.inkSecondary),
        minTileHeight: 56,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: c.onPrimary,
          minimumSize: const Size(64, 50),
          shape: pill,
          textStyle: text.labelLarge,
          padding: const EdgeInsets.symmetric(horizontal: 24),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.primary,
          minimumSize: const Size(44, 44),
          shape: pill,
          textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: c.primary,
          minimumSize: const Size(44, 44),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        floatingLabelStyle: WidgetStateTextStyle.resolveWith((states) {
          final color = states.contains(WidgetState.error)
              ? c.error
              : states.contains(WidgetState.focused)
              ? c.primary
              : c.inkSecondary;
          return TextStyle(
            fontFamily: fontFamily,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: color,
          );
        }),
        labelStyle: text.bodyLarge?.copyWith(color: c.inkSecondary),
        hintStyle: text.bodyLarge?.copyWith(color: c.inkSecondary),
        errorStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: c.error,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.primary,
        selectionHandleColor: c.primary,
        selectionColor: c.primarySoft,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        barrierColor: c.scrim,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FoodLogRadius.l),
        ),
        titleTextStyle: text.headlineSmall?.copyWith(fontSize: 20),
        contentTextStyle: text.bodyLarge?.copyWith(color: c.inkSecondary),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: c.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FoodLogRadius.l),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: c.scrim,
        showDragHandle: true,
        dragHandleColor: c.line,
        dragHandleSize: const Size(36, 5),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(FoodLogRadius.l),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        textStyle: text.bodyLarge,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.snackBarBackground,
        contentTextStyle: text.bodyMedium?.copyWith(color: c.snackBarText),
        actionTextColor: c.snackBarAction,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.background,
        selectedColor: c.primary,
        // Ausgewählte Chips liegen auf primary, die Schrift muss mitwechseln.
        labelStyle: text.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: WidgetStateColor.resolveWith(
            (states) =>
                states.contains(WidgetState.selected) ? c.onPrimary : c.ink,
          ),
        ),
        secondaryLabelStyle: text.bodyMedium?.copyWith(
          color: c.onPrimary,
          fontWeight: FontWeight.w700,
        ),
        side: BorderSide(color: c.line),
        shape: pill,
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: const WidgetStatePropertyAll(pill),
          minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
          side: WidgetStatePropertyAll(BorderSide(color: c.line)),
          textStyle: WidgetStatePropertyAll(
            text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? c.primarySoft
                : c.surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.selected) ? c.onPrimarySoft : c.ink,
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? c.onPrimary : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? c.primary : null,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? c.primary : null,
        ),
        checkColor: WidgetStatePropertyAll(c.onPrimary),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.primary,
        linearTrackColor: c.line,
      ),
    );
  }
}
