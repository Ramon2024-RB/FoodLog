import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/data/recipe_storage.dart';
import 'package:foodlog/domain/text_layout.dart';
import 'package:foodlog/widgets/editor_sheet.dart';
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

  testWidgets('„+“ bietet drei Wege an, Foto nur mit Texterkennung', (
    tester,
  ) async {
    await start(tester);
    await _openAddOptions(tester);
    expect(_inSheet('Rezept hinzufügen'), findsOneWidget);
    expect(_inSheet('Neues Rezept'), findsOneWidget);
    expect(_inSheet('Aus Foto oder Screenshot'), findsOneWidget);
    expect(_inSheet('Text einfügen'), findsOneWidget);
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
    expect(_inSheet('Text einfügen'), findsOneWidget);
  });

  testWidgets('leerer Zustand bietet Foto und Text an', (tester) async {
    await start(tester);
    expect(find.text('Noch keine Rezepte'), findsOneWidget);
    expect(find.text('Rezept anlegen'), findsOneWidget);
    expect(find.text('Aus Foto oder Screenshot'), findsOneWidget);
    expect(find.text('Text einfügen'), findsOneWidget);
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
}
