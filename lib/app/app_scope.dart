import 'package:material_ui/material_ui.dart';

import '../data/app_settings.dart';
import '../features/cooking/timer_alerts.dart';
import '../features/recipes/import/recipe_image_reader.dart';
import '../features/recipes/import/recipe_translator.dart';
import '../features/shopping/speech_input.dart';
import 'app_tab.dart';

/// Zentrale Dienste der App für alle Seiten: Einstellungen, Tab-Wechsel,
/// Mitteilungen der Kochtimer, Spracheingabe, Texterkennung und Übersetzung
/// für Rezepte und Neuaufbau nach einer Wiederherstellung.
class AppController {
  AppController({
    required this.settings,
    required this.timerAlerts,
    SpeechInput? speechInput,
    RecipeImageReader? recipeImageReader,
    RecipeTranslator? recipeTranslator,
  }) : speechInput = speechInput ?? PlatformSpeechInput(),
       recipeImageReader = recipeImageReader ?? PlatformRecipeImageReader(),
       recipeTranslator = recipeTranslator ?? PlatformRecipeTranslator();

  final AppSettings settings;
  final TimerAlerts timerAlerts;
  final SpeechInput speechInput;

  /// Bilder auswählen und Rezepttext darauf erkennen (nur auf dem Gerät).
  final RecipeImageReader recipeImageReader;

  /// Übersetzt englische Rezepte ins Deutsche (nur auf dem Gerät).
  final RecipeTranslator recipeTranslator;

  /// Aktiver Tab.
  final ValueNotifier<AppTab> tab = ValueNotifier(AppTab.today);

  /// `true`, sobald im Kochmodus auf ausgeschaltete Mitteilungen
  /// hingewiesen wurde (einmal je App-Start).
  bool timerAlertsHintShown = false;

  /// Wird erhöht, wenn alle Seiten neu aufgebaut werden müssen.
  final ValueNotifier<int> generation = ValueNotifier(0);

  /// Wechselt den Tab, z. B. für „Alle im Vorrat anzeigen“.
  void openTab(AppTab target) => tab.value = target;

  /// Baut nach dem Wiederherstellen eines Backups alle Seiten neu auf.
  void rebuildAll() {
    tab.value = AppTab.today;
    generation.value++;
  }

  void dispose() {
    tab.dispose();
    generation.dispose();
  }
}

class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.controller, required super.child});

  final AppController controller;

  static AppController of(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope fehlt im Widget-Baum.');
    return scope!.controller;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      controller != oldWidget.controller;
}
