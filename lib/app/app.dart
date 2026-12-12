import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/app_settings.dart';
import '../widgets/keyboard.dart';
import 'app_scope.dart';
import 'home_shell.dart';
import 'theme/foodlog_theme.dart';

class FoodLogApp extends StatelessWidget {
  const FoodLogApp({super.key, required this.controller});

  final AppController controller;

  ThemeMode _themeMode(Appearance appearance) => switch (appearance) {
    Appearance.system => ThemeMode.system,
    Appearance.light => ThemeMode.light,
    Appearance.dark => ThemeMode.dark,
  };

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: controller,
      child: ListenableBuilder(
        listenable: controller.settings,
        builder: (context, _) => MaterialApp(
          title: 'FoodLog',
          debugShowCheckedModeBanner: false,
          // Die App ist deutschsprachig; Datumsauswahl und Systemtexte
          // folgen.
          locale: const Locale('de', 'DE'),
          supportedLocales: const [Locale('de', 'DE')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: FoodLogTheme.light(),
          darkTheme: FoodLogTheme.dark(),
          themeMode: _themeMode(controller.settings.appearance),
          // Tastatur wie in iOS-Apps: Ziehen in Listen und Tippen daneben
          // schließen sie.
          scrollBehavior: const FoodLogScrollBehavior(),
          builder: (context, child) =>
              KeyboardDismissal(child: child ?? const SizedBox.shrink()),
          home: ValueListenableBuilder<int>(
            valueListenable: controller.generation,
            builder: (context, generation, _) =>
                HomeShell(key: ValueKey(generation)),
          ),
        ),
      ),
    );
  }
}

/// Nur Hochformat, wie in den Designvorgaben festgelegt.
Future<void> lockPortrait() =>
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
