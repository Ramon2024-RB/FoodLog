import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/app/app.dart';
import 'package:foodlog/app/app_scope.dart';
import 'package:foodlog/data/app_database.dart';
import 'package:foodlog/data/app_settings.dart';
import 'package:foodlog/domain/text_layout.dart';
import 'package:foodlog/features/cooking/timer_alerts.dart';
import 'package:foodlog/features/recipes/import/recipe_image_reader.dart';
import 'package:foodlog/features/recipes/import/recipe_translator.dart';
import 'package:foodlog/features/shopping/speech_input.dart';
import 'package:material_ui/material_ui.dart';

/// Mitteilungen ohne Plattform: merkt sich nur die Aufrufe.
class FakeTimerAlerts implements TimerAlerts {
  AlertPermission state = AlertPermission.notAsked;

  /// Antwort auf die Frage nach der Erlaubnis.
  bool allow = true;
  int prepareCalls = 0;
  int settingsOpened = 0;
  final List<int> scheduled = [];
  final List<int> cancelled = [];

  @override
  Future<AlertPermission> permission() async => state;

  @override
  Future<bool> prepare() async {
    prepareCalls++;
    state = allow ? AlertPermission.allowed : AlertPermission.denied;
    return allow;
  }

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
  }) async => scheduled.add(id);

  @override
  Future<void> cancel(int id) async => cancelled.add(id);

  @override
  Future<void> openSystemSettings() async => settingsOpened++;
}

/// Spracheingabe ohne Plattform: Text und Ende werden im Test ausgelöst.
class FakeSpeechInput implements SpeechInput {
  SpeechAvailability state = SpeechAvailability.unavailable;
  SpeechPermission permission = SpeechPermission.granted;
  int permissionRequests = 0;
  int settingsOpened = 0;
  bool recording = false;
  ValueChanged<String>? _onText;
  ValueChanged<bool>? _onEnd;

  /// Wird bei [stop] als letzter Text gemeldet.
  String finalText = '';

  @override
  Future<SpeechAvailability> availability() async => state;

  @override
  Future<SpeechPermission> requestPermission() async {
    permissionRequests++;
    return permission;
  }

  @override
  Future<void> start({
    required ValueChanged<String> onText,
    required ValueChanged<bool> onEnd,
  }) async {
    recording = true;
    _onText = onText;
    _onEnd = onEnd;
  }

  /// Meldet erkannten Text wie während einer Aufnahme.
  void hear(String text) => _onText?.call(text);

  @override
  Future<void> stop() async {
    recording = false;
    if (finalText.isNotEmpty) _onText?.call(finalText);
    _onEnd?.call(false);
  }

  @override
  Future<void> cancel() async => recording = false;

  @override
  Future<void> openSystemSettings() async => settingsOpened++;
}

/// Bildauswahl und Texterkennung ohne Plattform: liefert vorgegebene
/// Bilder und Zeilen.
class FakeRecipeImageReader implements RecipeImageReader {
  /// Texterkennung verfügbar (Foto und Text-Übernahme aus Bildern).
  bool available = true;

  /// Dokumentenscanner verfügbar (nur mit Texterkennung angeboten).
  bool canScan = true;

  /// Pfade, die Auswahl oder Scan liefern (leer = abgebrochen).
  List<String> picked = [];

  /// Gescannte Seiten über der Höchstzahl.
  int omittedPages = 0;

  /// Angefragte Quellen in der Reihenfolge der Aufrufe.
  final List<RecipeImageSource> sources = [];

  /// Fehler, mit dem Auswahl oder Scan scheitern, oder `null`.
  Object? pickFailure;

  /// Erkannte Zeilen je Bildpfad.
  Map<String, List<RecognizedLine>> lines = {};

  /// Fehlercode, mit dem die Erkennung scheitert, oder `null`.
  String? failure;
  final List<String> recognized = [];
  final List<String> discarded = [];

  @override
  Future<Set<RecipeImageSource>> availableSources() async => {
    if (available) RecipeImageSource.photoLibrary,
    if (available && canScan) RecipeImageSource.documentScan,
  };

  @override
  Future<PickedImages> pickImages(RecipeImageSource source) async {
    sources.add(source);
    if (pickFailure case final failure?) throw failure;
    return PickedImages(picked, omittedPages: omittedPages);
  }

  @override
  Future<List<RecognizedLine>> recognizeText(String path) async {
    recognized.add(path);
    if (failure case final code?) throw TextRecognitionException(code);
    return lines[path] ?? const [];
  }

  @override
  Future<void> discardImages(List<String> paths) async =>
      discarded.addAll(paths);
}

/// Übersetzung ohne Plattform: übersetzt über ein Wörterbuch, unbekannte
/// Texte mit vorangestelltem „DE:“.
class FakeRecipeTranslator implements RecipeTranslator {
  /// Übersetzung verfügbar.
  bool available = true;

  /// Übersetzungen bekannter Texte.
  Map<String, String> dictionary = {};

  /// Fehler, mit dem die Übersetzung scheitert, oder `null`.
  TranslationFailure? failure;

  /// Übersetzung erst nach [release] beenden (Fortschritt und Abbruch).
  bool hold = false;

  /// Aufträge in der Reihenfolge der Aufrufe.
  final List<List<String>> requests = [];
  int cancelCalls = 0;

  Completer<List<String>>? _pending;
  List<String> _held = const [];

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<String>> translate(List<String> texts) {
    requests.add(texts);
    if (failure case final failure?) {
      return Future.error(RecipeTranslationException(failure));
    }
    final result = [for (final text in texts) dictionary[text] ?? 'DE: $text'];
    if (!hold) return Future.value(result);
    final pending = Completer<List<String>>();
    _pending = pending;
    _held = result;
    return pending.future;
  }

  /// Beendet eine angehaltene Übersetzung.
  void release() {
    _pending?.complete(_held);
    _pending = null;
  }

  @override
  Future<void> cancel() async {
    cancelCalls++;
    _pending?.completeError(
      const RecipeTranslationException(TranslationFailure.cancelled),
    );
    _pending = null;
  }
}

/// Startet die App mit leerer Datenbank in einem eigenen Ordner.
class AppHarness {
  AppHarness._(this.directory, this.settings, this.alerts);

  final Directory directory;
  final AppSettings settings;
  final FakeTimerAlerts alerts;
  final FakeSpeechInput speech = FakeSpeechInput();
  final FakeRecipeImageReader imageReader = FakeRecipeImageReader();
  final FakeRecipeTranslator translator = FakeRecipeTranslator();

  static AppHarness create({Appearance appearance = Appearance.light}) {
    final directory = Directory.systemTemp.createTempSync('foodlog_app_');
    AppDatabase.useDirectory(directory.path);
    final settings = AppSettings();
    settings.setAppearance(appearance);
    return AppHarness._(directory, settings, FakeTimerAlerts());
  }

  /// Datenbank für das Anlegen von Testdaten.
  Future<AppDatabase> database() => AppDatabase.shared();

  late final AppController controller = AppController(
    settings: settings,
    timerAlerts: alerts,
    speechInput: speech,
    recipeImageReader: imageReader,
    recipeTranslator: translator,
  );

  Future<void> pump(WidgetTester tester, {double textScale = 1}) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(FoodLogApp(controller: controller));
    await settle(tester);
  }

  /// Lässt Datenbankzugriffe und Animationen abschließen.
  static Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  Future<void> dispose() async {
    final database = await AppDatabase.shared();
    database.close();
    AppDatabase.useDirectory(directory.path);
    directory.deleteSync(recursive: true);
  }
}
