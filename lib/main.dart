import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/app_scope.dart';
import 'app/app_shortcuts.dart';
import 'data/app_database.dart';
import 'data/app_settings.dart';
import 'data/recipe_storage.dart';
import 'features/cooking/timer_alerts.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  await lockPortrait();
  // Die Darstellung wird vor dem ersten Bild geladen, damit hell/dunkel
  // nicht umspringt.
  final settings = await AppSettings.load(await AppDatabase.directoryPath());
  final controller = AppController(
    settings: settings,
    timerAlerts: LocalTimerAlerts(settings),
  );
  runApp(FoodLogApp(controller: controller));
  unawaited(ShortcutLink(controller).attach());
  unawaited(removeUnusedPhotos());
}

/// Entfernt Fotodateien, die zu keinem Rezept mehr gehören, z. B. wenn die
/// App direkt nach dem Löschen eines Rezepts beendet wurde.
Future<void> removeUnusedPhotos() async {
  try {
    final recipes = RecipeStorage();
    await recipes.initialize();
    await recipes.removeUnusedPhotoFiles();
  } on Object catch (error) {
    debugPrint('FoodLog: Fotos nicht aufgeräumt – $error');
  }
}

/// Die mitgelieferte Schrift Nunito steht unter der SIL Open Font License;
/// der Lizenztext erscheint unter „Einstellungen → Lizenzen“.
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Nunito',
    ], await rootBundle.loadString('assets/fonts/nunito/OFL.txt'));
  });
}
