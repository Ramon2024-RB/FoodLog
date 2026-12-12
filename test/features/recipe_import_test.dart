import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/data/recipe_storage.dart';
import 'package:foodlog/domain/text_layout.dart';
import 'package:foodlog/features/recipes/import/recipe_image_reader.dart';
import 'package:foodlog/widgets/editor_sheet.dart';
import 'package:foodlog/widgets/empty_state.dart';
import 'package:foodlog/widgets/floating_tab_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

// Alle Rezepttexte sind für die Tests erfunden.

const String _pastedRecipe = '''
Ofenkartoffeln mit Kräuterquark
Für 2 Portionen
Zubereitungszeit: 45 Min.
Zutaten
600 g Kartoffeln
2 EL Olivenöl
250 g Quark
etwas Schnittlauch
Zubereitung
1. Kartoffeln halbieren und mit Öl mischen.
2. Bei 200 °C etwa 35 Minuten backen.
3. Quark mit Schnittlauch verrühren und dazu servieren.
''';

const String _englishRecipe = '''
Buttermilk Pancakes
Serves 4
Ingredients
1 1/2 cups all-purpose flour
2 tbsp sugar
1 1/4 cups buttermilk
2 large eggs
Directions
1. Whisk everything together until just combined.
2. Keep the pancakes warm in a 200°F oven.
''';

/// Text des Eingabefelds, das [text] enthält.
bool _hasField(WidgetTester tester, String text) => tester
    .widgetList<TextField>(find.byType(TextField))
    .any((field) => field.controller?.text == text);

Future<void> _openRecipes(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(FloatingTabBar),
      matching: find.text('Rezepte'),
    ),
  );
  await AppHarness.settle(tester);
}

Future<void> _openAddOptions(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Rezept hinzufügen'));
  await AppHarness.settle(tester);
}

/// Eintrag im geöffneten Auswahl-Sheet (der leere Zustand dahinter zeigt
/// dieselben Beschriftungen).
Finder _inSheet(String label) =>
    find.descendant(of: find.byType(BottomSheet), matching: find.text(label));

Future<void> _choose(WidgetTester tester, String label) async {
  await tester.tap(_inSheet(label));
  await AppHarness.settle(tester);
}

/// Die Auswahl „Rezept hinzufügen“ ist mit allen vier Wegen offen.
void _expectAddOptions() {
  expect(_inSheet('Rezept hinzufügen'), findsOneWidget);
  expect(_inSheet('Kochbuchseite scannen'), findsOneWidget);
  expect(_inSheet('Neues Rezept'), findsOneWidget);
  expect(_inSheet('Aus Foto oder Screenshot'), findsOneWidget);
  expect(_inSheet('Text einfügen'), findsOneWidget);
}

/// Titelfeld des geöffneten Rezepteditors.
Finder get _editorTitle => find
    .descendant(of: find.byType(EditorSheet), matching: find.byType(TextField))
    .first;

/// Gespeicherte Rezepte direkt aus der Datenbank.
Future<List<Recipe>> _storedRecipes(WidgetTester tester) async {
  final recipes = await tester.runAsync(() async {
    final storage = RecipeStorage();
    await storage.initialize();
    return storage.getRecipes();
  });
  return recipes!;
}

RecognizedLine _line(String text, double top) =>
    RecognizedLine(text, left: 0.1, top: top, width: 0.5, height: 0.025);

void main() {
  late AppHarness harness;

  tearDown(() => harness.dispose());

  Future<void> start(WidgetTester tester) async {
    harness = AppHarness.create();
    await tester.runAsync(() async {
      await harness.database();
      await harness.settings.hideGettingStarted();
    });
    await harness.pump(tester);
    await _openRecipes(tester);
  }

  testWidgets('„+“ bietet vier Wege an, „Kochbuchseite scannen“ oben', (
    tester,
  ) async {
    await start(tester);
    await _openAddOptions(tester);
    expect(_inSheet('Rezept hinzufügen'), findsOneWidget);
    expect(_inSheet('Kochbuchseite scannen'), findsOneWidget);
    expect(_inSheet('Mit der Kamera, auch mehrere Seiten'), findsOneWidget);
    expect(_inSheet('Neues Rezept'), findsOneWidget);
    expect(_inSheet('Aus Foto oder Screenshot'), findsOneWidget);
    expect(_inSheet('Text einfügen'), findsOneWidget);
    expect(
      tester.getTopLeft(_inSheet('Kochbuchseite scannen')).dy,
      lessThan(tester.getTopLeft(_inSheet('Neues Rezept')).dy),
    );
  });

  testWidgets('ohne Dokumentenscanner (z. B. Simulator) fehlt nur der Scan', (
    tester,
  ) async {
    harness = AppHarness.create();
    harness.imageReader.canScan = false;
    await tester.runAsync(() async {
      await harness.database();
      await harness.settings.hideGettingStarted();
    });
    await harness.pump(tester);
    await _openRecipes(tester);
    expect(find.text('Kochbuchseite scannen'), findsNothing);
    await _openAddOptions(tester);
    expect(find.text('Kochbuchseite scannen'), findsNothing);
    expect(_inSheet('Aus Foto oder Screenshot'), findsOneWidget);
  });

  testWidgets('ohne Texterkennung (z. B. Android) fehlt „Aus Foto“', (
    tester,
  ) async {
    harness = AppHarness.create();
    harness.imageReader.available = false;
    await tester.runAsync(() async {
      await harness.database();
      await harness.settings.hideGettingStarted();
    });
    await harness.pump(tester);
    await _openRecipes(tester);
    await _openAddOptions(tester);
    expect(_inSheet('Neues Rezept'), findsOneWidget);
    expect(find.text('Aus Foto oder Screenshot'), findsNothing);
    expect(find.text('Kochbuchseite scannen'), findsNothing);
    expect(_inSheet('Text einfügen'), findsOneWidget);
  });

  testWidgets('leerer Zustand hat genau einen Button, der die Auswahl '
      'öffnet', (tester) async {
    await start(tester);
    expect(find.text('Noch keine Rezepte'), findsOneWidget);
    final empty = find.byType(EmptyState);
    expect(
      find.descendant(
        of: empty,
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: empty, matching: find.text('Rezept hinzufügen')),
      findsOneWidget,
    );
    expect(find.text('Rezept anlegen'), findsNothing);
    expect(find.text('Kochbuchseite scannen'), findsNothing);
    expect(find.text('Aus Foto oder Screenshot'), findsNothing);
    expect(find.text('Text einfügen'), findsNothing);

    await tester.tap(
      find.descendant(of: empty, matching: find.text('Rezept hinzufügen')),
    );
    await AppHarness.settle(tester);
    _expectAddOptions();
  });

  testWidgets('Text einfügen füllt den Editor vor, gespeichert wird erst '
      'nach „Speichern“', (tester) async {
    await start(tester);
    await _openAddOptions(tester);
    await _choose(tester, 'Text einfügen');

    expect(find.text('Aus Zwischenablage einfügen'), findsOneWidget);
    await tester.enterText(find.byType(TextField), _pastedRecipe);
    await tester.pump();
    await tester.tap(find.text('Weiter'));
    await AppHarness.settle(tester);

    expect(find.text('Neues Rezept'), findsOneWidget);
    expect(find.text('Automatisch erkannt – bitte prüfen.'), findsOneWidget);
    expect(find.text('Ofenkartoffeln mit Kräuterquark'), findsOneWidget);
    expect(find.text('45'), findsOneWidget);
    expect(await _storedRecipes(tester), isEmpty);

    await tester.tap(find.text('Speichern'));
    await AppHarness.settle(tester);
    final recipes = await _storedRecipes(tester);
    expect(recipes, hasLength(1));
    final recipe = recipes.single;
    expect(recipe.title, 'Ofenkartoffeln mit Kräuterquark');
    expect(recipe.yieldCount, 2);
    expect(recipe.minutes, 45);
    expect(recipe.ingredientLines, [
      '600 g Kartoffeln',
      '2 EL Olivenöl',
      '250 g Quark',
      'etwas Schnittlauch',
    ]);
    expect(recipe.steps, hasLength(3));
    expect(
      recipe.steps.last,
      'Quark mit Schnittlauch verrühren und dazu '
      'servieren.',
    );
  });

  group('englisches Rezept', () {
    Future<void> paste(WidgetTester tester, String text) async {
      // Hohe Ansicht, damit alle Felder des Editors gebaut werden.
      tester.view.physicalSize = const Size(800, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _openAddOptions(tester);
      await _choose(tester, 'Text einfügen');
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();
      await tester.tap(find.text('Weiter'));
      await AppHarness.settle(tester);
    }

    testWidgets('Mengen sind umgerechnet, der Hinweis nennt Sprache und '
        'Umrechnung', (tester) async {
      await start(tester);
      await paste(tester, _englishRecipe);

      expect(find.text('Englisches Rezept erkannt.'), findsOneWidget);
      expect(find.text('Mengen in g/ml umgerechnet.'), findsOneWidget);
      expect(find.text('Mengen umrechnen'), findsOneWidget);
      expect(_hasField(tester, '180 g all-purpose flour'), isTrue);
      expect(_hasField(tester, '2 EL sugar'), isTrue);
      expect(_hasField(tester, '300 ml buttermilk'), isTrue);
      expect(
        _hasField(tester, 'Keep the pancakes warm in a 95 °C oven.'),
        isTrue,
      );

      await tester.tap(find.text('Speichern'));
      await AppHarness.settle(tester);
      final recipe = (await _storedRecipes(tester)).single;
      expect(recipe.yieldCount, 4);
      expect(recipe.ingredientLines, [
        '180 g all-purpose flour',
        '2 EL sugar',
        '300 ml buttermilk',
        '2 large eggs',
      ]);
    });

    testWidgets('„Mengen umrechnen“ aus zeigt die Original-Mengen, '
        'bearbeitete Zeilen bleiben', (tester) async {
      await start(tester);
      await paste(tester, _englishRecipe);

      final sugar = find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.controller?.text == '2 EL sugar',
      );
      await tester.enterText(sugar, '2 EL brown sugar');
      await tester.pump();

      await tester.tap(find.text('Mengen umrechnen'));
      await AppHarness.settle(tester);
      expect(find.text('Mengen wie im Original.'), findsOneWidget);
      expect(_hasField(tester, '1 1/2 cups all-purpose flour'), isTrue);
      expect(_hasField(tester, '1 1/4 cups buttermilk'), isTrue);
      expect(_hasField(tester, '2 EL brown sugar'), isTrue);
      expect(
        _hasField(tester, 'Keep the pancakes warm in a 200°F oven.'),
        isTrue,
      );

      await tester.tap(find.text('Mengen umrechnen'));
      await AppHarness.settle(tester);
      expect(find.text('Mengen in g/ml umgerechnet.'), findsOneWidget);
      expect(_hasField(tester, '180 g all-purpose flour'), isTrue);
      expect(_hasField(tester, '2 EL brown sugar'), isTrue);

      await tester.tap(find.text('Mengen umrechnen'));
      await AppHarness.settle(tester);
      await tester.tap(find.text('Speichern'));
      await AppHarness.settle(tester);
      expect((await _storedRecipes(tester)).single.ingredientLines, [
        '1 1/2 cups all-purpose flour',
        '2 EL brown sugar',
        '1 1/4 cups buttermilk',
        '2 large eggs',
      ]);
    });

    testWidgets('deutsches Rezept: kein Sprachhinweis, kein Schalter', (
      tester,
    ) async {
      await start(tester);
      await paste(tester, _pastedRecipe);
      expect(find.text('Automatisch erkannt – bitte prüfen.'), findsOneWidget);
      expect(find.text('Englisches Rezept erkannt.'), findsNothing);
      expect(find.text('Mengen umrechnen'), findsNothing);
      expect(_hasField(tester, '600 g Kartoffeln'), isTrue);
    });

    testWidgets('britisches Rezept in Gramm: Sprachhinweis ohne Schalter', (
      tester,
    ) async {
      await start(tester);
      await paste(tester, '''
Easy Flapjacks
Makes 12
Ingredients
250g rolled oats
125g butter
125g light brown sugar
Method
Melt the butter with the sugar, stir in the oats and bake for 20 minutes.
''');
      expect(find.text('Englisches Rezept erkannt.'), findsOneWidget);
      expect(find.text('Mengen umrechnen'), findsNothing);
      expect(_hasField(tester, '250g rolled oats'), isTrue);
    });
  });

  testWidgets('„Aus Zwischenablage einfügen“ übernimmt den Text', (
    tester,
  ) async {
    await start(tester);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => call.method == 'Clipboard.getData'
          ? <String, Object?>{'text': _pastedRecipe}
          : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await _openAddOptions(tester);
    await _choose(tester, 'Text einfügen');
    await tester.tap(find.text('Aus Zwischenablage einfügen'));
    await AppHarness.settle(tester);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      _pastedRecipe.trim(),
    );
  });

  testWidgets('Abbrechen nach einer Übernahme fragt nach', (tester) async {
    await start(tester);
    await _openAddOptions(tester);
    await _choose(tester, 'Text einfügen');
    await tester.enterText(find.byType(TextField), _pastedRecipe);
    await tester.pump();
    await tester.tap(find.text('Weiter'));
    await AppHarness.settle(tester);

    await tester.tap(find.text('Abbrechen'));
    await AppHarness.settle(tester);
    expect(find.text('Änderungen verwerfen?'), findsOneWidget);
    await tester.tap(find.text('Verwerfen'));
    await AppHarness.settle(tester);
    expect(find.text('Automatisch erkannt – bitte prüfen.'), findsNothing);
    expect(await _storedRecipes(tester), isEmpty);
  });

  testWidgets('Foto: zwei Screenshots ergeben ein Rezept, Bilder werden '
      'gelöscht', (tester) async {
    await start(tester);
    harness.imageReader
      ..picked = ['/tmp/eins.jpg', '/tmp/zwei.jpg']
      ..lines = {
        '/tmp/eins.jpg': [
          _line('Zitronen-Couscous', 0.05),
          _line('Zutaten', 0.15),
          _line('200 g Couscous', 0.185),
          _line('1 Zitrone', 0.22),
          _line('vegetarisch', 0.4),
        ],
        '/tmp/zwei.jpg': [
          _line('Zubereitung', 0.05),
          _line('Couscous mit heißem Wasser übergießen.', 0.085),
          _line('Mit Zitronensaft abschmecken.', 0.12),
        ],
      };
    await _openAddOptions(tester);
    await _choose(tester, 'Aus Foto oder Screenshot');

    expect(harness.imageReader.recognized, ['/tmp/eins.jpg', '/tmp/zwei.jpg']);
    expect(find.text('Automatisch erkannt – bitte prüfen.'), findsOneWidget);
    expect(
      find.text('1 Zeile steht unten unter „Nicht zugeordnet“.'),
      findsOneWidget,
    );
    expect(find.text('Zitronen-Couscous'), findsOneWidget);
    // Bilder bleiben bis zum Schließen des Editors (Titelbild-Auswahl).
    expect(harness.imageReader.discarded, isEmpty);

    // Unsichere Zeile als Notiz übernehmen.
    await tester.scrollUntilVisible(
      find.text('vegetarisch'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(EditorSheet),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(find.text('vegetarisch'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('vegetarisch'));
    await AppHarness.settle(tester);
    await tester.tap(find.text('Zu den Notizen'));
    await AppHarness.settle(tester);
    expect(find.text('Nicht zugeordnet'), findsNothing);

    await tester.tap(find.text('Speichern'));
    await AppHarness.settle(tester);
    final recipe = (await _storedRecipes(tester)).single;
    expect(recipe.title, 'Zitronen-Couscous');
    expect(recipe.ingredientLines, ['200 g Couscous', '1 Zitrone']);
    expect(recipe.steps, [
      'Couscous mit heißem Wasser übergießen.',
      'Mit Zitronensaft abschmecken.',
    ]);
    expect(recipe.description, 'vegetarisch');
    expect(harness.imageReader.discarded, ['/tmp/eins.jpg', '/tmp/zwei.jpg']);
  });

  testWidgets('Foto ohne Text: freundliche Meldung, Bild wird gelöscht', (
    tester,
  ) async {
    await start(tester);
    harness.imageReader.picked = ['/tmp/leer.jpg'];
    await _openAddOptions(tester);
    await _choose(tester, 'Aus Foto oder Screenshot');

    expect(find.text('Auf dem Bild wurde kein Text erkannt.'), findsOneWidget);
    expect(find.text('Automatisch erkannt – bitte prüfen.'), findsNothing);
    expect(harness.imageReader.discarded, ['/tmp/leer.jpg']);
  });

  testWidgets('Fehler der Erkennung wird verständlich gemeldet', (
    tester,
  ) async {
    await start(tester);
    harness.imageReader
      ..picked = ['/tmp/kaputt.jpg']
      ..failure = 'unreadable_image';
    await _openAddOptions(tester);
    await _choose(tester, 'Aus Foto oder Screenshot');

    expect(
      find.textContaining('Der Text konnte nicht erkannt werden.'),
      findsOneWidget,
    );
    expect(find.text('Text wird erkannt …'), findsNothing);
    expect(harness.imageReader.discarded, ['/tmp/kaputt.jpg']);
  });

  testWidgets('Abbrechen der Bildauswahl ändert nichts', (tester) async {
    await start(tester);
    await _openAddOptions(tester);
    await _choose(tester, 'Aus Foto oder Screenshot');
    expect(harness.imageReader.recognized, isEmpty);
    expect(find.text('Noch keine Rezepte'), findsOneWidget);
  });

  testWidgets('Scan: zwei Seiten füllen den Editor vor, Seiten werden nach '
      'dem Schließen gelöscht', (tester) async {
    await start(tester);
    harness.imageReader
      ..picked = ['/tmp/scan-1.jpg', '/tmp/scan-2.jpg']
      ..lines = {
        '/tmp/scan-1.jpg': [
          _line('Linsensuppe', 0.05),
          _line('Zutaten', 0.15),
          _line('200 g rote Linsen', 0.185),
          _line('1 Zwiebel', 0.22),
        ],
        '/tmp/scan-2.jpg': [
          _line('Zubereitung', 0.05),
          _line('Zwiebel anschwitzen.', 0.085),
          _line('Linsen zugeben und 15 Minuten kochen.', 0.12),
        ],
      };
    await _openAddOptions(tester);
    await _choose(tester, 'Kochbuchseite scannen');

    expect(harness.imageReader.sources, [RecipeImageSource.documentScan]);
    expect(harness.imageReader.recognized, [
      '/tmp/scan-1.jpg',
      '/tmp/scan-2.jpg',
    ]);
    expect(find.text('Automatisch erkannt – bitte prüfen.'), findsOneWidget);
    expect(find.text('Linsensuppe'), findsOneWidget);
    expect(harness.imageReader.discarded, isEmpty);

    await tester.tap(find.text('Speichern'));
    await AppHarness.settle(tester);
    final recipe = (await _storedRecipes(tester)).single;
    expect(recipe.title, 'Linsensuppe');
    expect(recipe.ingredientLines, ['200 g rote Linsen', '1 Zwiebel']);
    expect(recipe.steps, [
      'Zwiebel anschwitzen.',
      'Linsen zugeben und 15 Minuten kochen.',
    ]);
    expect(harness.imageReader.discarded, [
      '/tmp/scan-1.jpg',
      '/tmp/scan-2.jpg',
    ]);
  });

  testWidgets('Scan mit mehr als 6 Seiten weist auf die ausgewerteten hin', (
    tester,
  ) async {
    await start(tester);
    harness.imageReader
      ..picked = [for (var page = 1; page <= 6; page++) '/tmp/s$page.jpg']
      ..omittedPages = 2
      ..lines = {
        '/tmp/s1.jpg': [
          _line('Linsensuppe', 0.05),
          _line('Zutaten', 0.15),
          _line('200 g rote Linsen', 0.185),
        ],
      };
    await _openAddOptions(tester);
    await _choose(tester, 'Kochbuchseite scannen');

    expect(
      find.text('Ausgewertet wurden die ersten 6 von 8 Seiten.'),
      findsOneWidget,
    );
    expect(find.text('Linsensuppe'), findsOneWidget);

    // Die erste Seite lässt sich ausdrücklich als Rezeptfoto wählen.
    await tester.tap(find.text('Foto hinzufügen'));
    await AppHarness.settle(tester);
    expect(find.text('Erstes Bild der Übernahme'), findsOneWidget);
  });

  testWidgets('Abbruch des Scans ändert nichts und meldet nichts', (
    tester,
  ) async {
    await start(tester);
    await _openAddOptions(tester);
    await _choose(tester, 'Kochbuchseite scannen');
    expect(harness.imageReader.sources, [RecipeImageSource.documentScan]);
    expect(harness.imageReader.recognized, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Text wird erkannt …'), findsNothing);
    expect(find.text('Noch keine Rezepte'), findsOneWidget);
  });

  testWidgets('gescannte Seite ohne Text: Meldung, Seite wird gelöscht', (
    tester,
  ) async {
    await start(tester);
    harness.imageReader.picked = ['/tmp/leer-scan.jpg'];
    await _openAddOptions(tester);
    await _choose(tester, 'Kochbuchseite scannen');
    expect(find.text('Auf der Seite wurde kein Text erkannt.'), findsOneWidget);
    expect(harness.imageReader.discarded, ['/tmp/leer-scan.jpg']);
  });

  testWidgets('verweigerte Kamera: Hinweis auf die Einstellungen', (
    tester,
  ) async {
    await start(tester);
    harness.imageReader.pickFailure = const CameraAccessDeniedException();
    await _openAddOptions(tester);
    await _choose(tester, 'Kochbuchseite scannen');
    expect(
      find.text(
        'Erlaube FoodLog in den Einstellungen den Zugriff auf die Kamera, '
        'um Kochbuchseiten zu scannen.',
      ),
      findsOneWidget,
    );
    expect(harness.imageReader.recognized, isEmpty);
  });

  testWidgets('Fehler des Scans wird verständlich gemeldet', (tester) async {
    await start(tester);
    harness.imageReader.pickFailure = PlatformException(code: 'scan_failed');
    await _openAddOptions(tester);
    await _choose(tester, 'Kochbuchseite scannen');
    expect(
      find.textContaining('Der Scan konnte nicht übernommen werden.'),
      findsOneWidget,
    );
  });

  group('Jeder Weg zu einem neuen Rezept zeigt die Auswahl', () {
    Future<void> startToday(
      WidgetTester tester, {
      required bool welcome,
    }) async {
      harness = AppHarness.create();
      await tester.runAsync(() async {
        await harness.database();
        if (!welcome) await harness.settings.hideGettingStarted();
      });
      await harness.pump(tester);
    }

    testWidgets('Heute: Willkommenskarte „Erstes Rezept anlegen“', (
      tester,
    ) async {
      await startToday(tester, welcome: true);
      await tester.tap(find.text('Erstes Rezept anlegen'));
      await AppHarness.settle(tester);
      _expectAddOptions();
    });

    testWidgets('Heute: Hero-Karte „Rezept anlegen“', (tester) async {
      await startToday(tester, welcome: false);
      expect(find.text('Was kochen wir heute?'), findsOneWidget);
      await tester.tap(find.text('Rezept anlegen'));
      await AppHarness.settle(tester);
      _expectAddOptions();
    });

    Future<void> openFolder(WidgetTester tester, String name) async {
      harness = AppHarness.create();
      await tester.runAsync(() async {
        await harness.database();
        await harness.settings.hideGettingStarted();
        final recipes = RecipeStorage();
        await recipes.initialize();
        recipes.saveFolder(
          const RecipeFolder(id: 'f1', name: 'Suppen', parentId: null),
        );
      });
      await harness.pump(tester);
      await _openRecipes(tester);
      await tester.tap(find.text(name).first);
      await AppHarness.settle(tester);
      await _openAddOptions(tester);
      _expectAddOptions();
    }

    testWidgets('Ordner: „Neues Rezept“ belegt den Ordner vor', (tester) async {
      await openFolder(tester, 'Suppen');
      await _choose(tester, 'Neues Rezept');
      expect(
        find.descendant(
          of: find.byType(EditorSheet),
          matching: find.text('Suppen'),
        ),
        findsOneWidget,
      );
      await tester.enterText(_editorTitle, 'Linsensuppe');
      await tester.pump();
      await tester.tap(find.text('Speichern'));
      await AppHarness.settle(tester);

      final recipe = (await _storedRecipes(tester)).single;
      expect(recipe.title, 'Linsensuppe');
      expect(recipe.folderIds, ['f1']);
      expect(recipe.favorite, isFalse);
    });

    testWidgets('Ordner: „Text einfügen“ belegt den Ordner vor', (
      tester,
    ) async {
      await openFolder(tester, 'Suppen');
      await _choose(tester, 'Text einfügen');
      await tester.enterText(find.byType(TextField), _pastedRecipe);
      await tester.pump();
      await tester.tap(find.text('Weiter'));
      await AppHarness.settle(tester);

      expect(find.text('Automatisch erkannt – bitte prüfen.'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(EditorSheet),
          matching: find.text('Suppen'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Speichern'));
      await AppHarness.settle(tester);

      final recipe = (await _storedRecipes(tester)).single;
      expect(recipe.title, 'Ofenkartoffeln mit Kräuterquark');
      expect(recipe.folderIds, ['f1']);
    });

    testWidgets('Favoriten: Übernahme aus Foto wird Favorit', (tester) async {
      await openFolder(tester, 'Favoriten');
      harness.imageReader
        ..picked = ['/tmp/favorit.jpg']
        ..lines = {
          '/tmp/favorit.jpg': [
            _line('Tomatensuppe', 0.05),
            _line('Zutaten', 0.15),
            _line('500 g Tomaten', 0.185),
          ],
        };
      await _choose(tester, 'Aus Foto oder Screenshot');
      expect(find.text('Automatisch erkannt – bitte prüfen.'), findsOneWidget);
      await tester.tap(find.text('Speichern'));
      await AppHarness.settle(tester);

      final recipe = (await _storedRecipes(tester)).single;
      expect(recipe.title, 'Tomatensuppe');
      expect(recipe.favorite, isTrue);
      expect(recipe.folderIds, isEmpty);
    });
  });
}
