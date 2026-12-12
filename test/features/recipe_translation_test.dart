import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/data/recipe_storage.dart';
import 'package:foodlog/features/recipes/import/recipe_translator.dart';
import 'package:foodlog/widgets/floating_tab_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

// Alle Rezepttexte und Übersetzungen sind für die Tests erfunden.

const String _englishRecipe = '''
Buttermilk Pancakes
vegetarian
Serves 4
Ingredients
For the batter
1 1/2 cups all-purpose flour
2 tbsp sugar
1 1/4 cups buttermilk
2 large eggs
Directions
1. Whisk everything together until just combined.
2. Keep the pancakes warm in a 200°F oven.
Notes
Serve with maple syrup.
''';

const String _germanRecipe = '''
Linsensalat
Zutaten
200 g Linsen
3 EL Essig
Zubereitung
1. Linsen weich kochen und abkühlen lassen.
2. Mit Essig mischen.
''';

const Map<String, String> _dictionary = {
  'Buttermilk Pancakes': 'Buttermilch-Pfannkuchen',
  'vegetarian': 'vegetarisch',
  'For the batter': 'Für den Teig',
  'all-purpose flour': 'Weizenmehl',
  'sugar': 'Zucker',
  'buttermilk': 'Buttermilch',
  'large eggs': 'große Eier',
  'Whisk everything together until just combined.':
      'Alles verquirlen, bis es gerade verbunden ist.',
  'Keep the pancakes warm in a 200°F oven.':
      'Die Pfannkuchen im 200°F heißen Ofen warm halten.',
  'Keep the pancakes warm in a 95 °C oven.':
      'Die Pfannkuchen im 95 °C heißen Ofen warm halten.',
  'Serve with maple syrup.': 'Mit Ahornsirup servieren.',
};

const String _translate = 'Ins Deutsche übersetzen';
const String _original = 'Original anzeigen';
const String _translatedNotice = 'Ins Deutsche übersetzt – bitte prüfen.';

/// Ein Eingabefeld enthält [text].
bool _hasField(WidgetTester tester, String text) => tester
    .widgetList<TextField>(find.byType(TextField))
    .any((field) => field.controller?.text == text);

Finder _field(String text) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.controller?.text == text,
);

Future<List<Recipe>> _storedRecipes(WidgetTester tester) async {
  final recipes = await tester.runAsync(() async {
    final storage = RecipeStorage();
    await storage.initialize();
    return storage.getRecipes();
  });
  return recipes!;
}

void main() {
  late AppHarness harness;

  tearDown(() => harness.dispose());

  /// Startet die App und übernimmt [text] über „Text einfügen“.
  Future<void> paste(
    WidgetTester tester,
    String text, {
    bool available = true,
  }) async {
    harness = AppHarness.create();
    harness.translator
      ..available = available
      ..dictionary = _dictionary;
    await tester.runAsync(() async {
      await harness.database();
      await harness.settings.hideGettingStarted();
    });
    await harness.pump(tester);
    // Hohe Ansicht, damit alle Felder des Editors gebaut werden.
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    await tester.tap(
      find.descendant(
        of: find.byType(FloatingTabBar),
        matching: find.text('Rezepte'),
      ),
    );
    await AppHarness.settle(tester);
    await tester.tap(find.byTooltip('Rezept hinzufügen'));
    await AppHarness.settle(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Text einfügen'),
      ),
    );
    await AppHarness.settle(tester);
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    await tester.tap(find.text('Weiter'));
    await AppHarness.settle(tester);
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await AppHarness.settle(tester);
  }

  group('Button „Ins Deutsche übersetzen“', () {
    testWidgets('bei englischem Rezept und verfügbarer Übersetzung', (
      tester,
    ) async {
      await paste(tester, _englishRecipe);
      expect(find.text('Englisches Rezept erkannt.'), findsOneWidget);
      expect(find.text(_translate), findsOneWidget);
      expect(
        tester.getSemantics(find.text(_translate)),
        isSemantics(
          label: _translate,
          isButton: true,
          hasTapAction: true,
        ),
      );
      expect(harness.translator.requests, isEmpty);
    });

    testWidgets('fehlt, wenn die Übersetzung nicht verfügbar ist', (
      tester,
    ) async {
      await paste(tester, _englishRecipe, available: false);
      expect(find.text('Englisches Rezept erkannt.'), findsOneWidget);
      expect(find.text(_translate), findsNothing);
    });

    testWidgets('fehlt bei deutschen Rezepten', (tester) async {
      await paste(tester, _germanRecipe);
      expect(find.text('Automatisch erkannt – bitte prüfen.'), findsOneWidget);
      expect(find.text(_translate), findsNothing);
    });
  });

  testWidgets('übersetzt alle Teile, Mengen bleiben, „Mengen umrechnen“ '
      'und „Original anzeigen“ funktionieren', (tester) async {
    await paste(tester, _englishRecipe);
    await tapText(tester, _translate);

    // Ein Auftrag ohne Doppelte; Mengen werden nicht mitgeschickt.
    final request = harness.translator.requests.single;
    expect(request, containsAll(_dictionary.keys));
    expect(request.toSet(), hasLength(request.length));
    expect(request.any((text) => RegExp(r'^\d').hasMatch(text)), isFalse);

    expect(find.text(_translatedNotice), findsOneWidget);
    expect(find.text('Englisches Rezept erkannt.'), findsNothing);
    expect(find.text(_original), findsOneWidget);
    expect(find.text(_translate), findsNothing);
    for (final text in [
      'Buttermilch-Pfannkuchen',
      'Für den Teig',
      '180 g Weizenmehl',
      '2 EL Zucker',
      '300 ml Buttermilch',
      '2 große Eier',
      'Alles verquirlen, bis es gerade verbunden ist.',
      'Die Pfannkuchen im 95 °C heißen Ofen warm halten.',
      'Mit Ahornsirup servieren.',
    ]) {
      expect(_hasField(tester, text), isTrue, reason: text);
    }
    expect(find.text('vegetarisch'), findsOneWidget);

    // Original-Mengen auf Deutsch; Löffelmaße heißen EL.
    await tapText(tester, 'Mengen umrechnen');
    expect(_hasField(tester, '1 1/2 cups Weizenmehl'), isTrue);
    expect(_hasField(tester, '2 EL Zucker'), isTrue);
    expect(_hasField(tester, '1 1/4 cups Buttermilch'), isTrue);
    expect(
      _hasField(tester, 'Die Pfannkuchen im 200°F heißen Ofen warm halten.'),
      isTrue,
    );
    await tapText(tester, 'Mengen umrechnen');
    expect(_hasField(tester, '180 g Weizenmehl'), isTrue);

    // Zurück zum englischen Original und wieder auf Deutsch, ohne neuen
    // Auftrag.
    await tapText(tester, _original);
    expect(find.text('Englisches Rezept erkannt.'), findsOneWidget);
    expect(_hasField(tester, 'Buttermilk Pancakes'), isTrue);
    expect(_hasField(tester, '180 g all-purpose flour'), isTrue);
    expect(_hasField(tester, 'For the batter'), isTrue);
    expect(find.text('vegetarian'), findsOneWidget);
    await tapText(tester, _translate);
    expect(harness.translator.requests, hasLength(1));
    expect(_hasField(tester, '180 g Weizenmehl'), isTrue);

    await tapText(tester, 'Speichern');
    final recipe = (await _storedRecipes(tester)).single;
    expect(recipe.title, 'Buttermilch-Pfannkuchen');
    expect(
      [for (final entry in recipe.ingredients) entry.text],
      [
        'Für den Teig',
        '180 g Weizenmehl',
        '2 EL Zucker',
        '300 ml Buttermilch',
        '2 große Eier',
      ],
    );
    expect(
      recipe.steps.last,
      'Die Pfannkuchen im 95 °C heißen Ofen warm halten.',
    );
    expect(recipe.description, 'Mit Ahornsirup servieren.');
  });

  testWidgets('bearbeitete Zeilen bleiben, wie sie sind', (tester) async {
    await paste(tester, _englishRecipe);
    await tester.enterText(_field('2 EL sugar'), '2 EL brown sugar');
    await tester.enterText(_field('Buttermilk Pancakes'), 'Fluffy Pancakes');
    await tester.pump();

    await tapText(tester, _translate);
    final request = harness.translator.requests.single;
    expect(request, isNot(contains('brown sugar')));
    expect(request, isNot(contains('Buttermilk Pancakes')));
    expect(_hasField(tester, '2 EL brown sugar'), isTrue);
    expect(_hasField(tester, 'Fluffy Pancakes'), isTrue);
    expect(_hasField(tester, '180 g Weizenmehl'), isTrue);

    // Auch beim Umschalten bleiben sie stehen.
    await tapText(tester, 'Mengen umrechnen');
    await tapText(tester, _original);
    expect(_hasField(tester, '2 EL brown sugar'), isTrue);
    expect(_hasField(tester, '1 1/2 cups all-purpose flour'), isTrue);
  });

  testWidgets('„Wird übersetzt …“ lässt sich abbrechen', (tester) async {
    await paste(tester, _englishRecipe);
    harness.translator.hold = true;
    await tester.tap(find.text(_translate));
    await tester.pump();
    expect(find.text('Wird übersetzt …'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Abbrechen'),
      ),
    );
    await AppHarness.settle(tester);
    expect(find.text('Wird übersetzt …'), findsNothing);
    expect(harness.translator.cancelCalls, 1);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text(_translate), findsOneWidget);
    expect(_hasField(tester, '180 g all-purpose flour'), isTrue);
  });

  testWidgets('Fortschritt verschwindet nach der Übersetzung', (tester) async {
    await paste(tester, _englishRecipe);
    harness.translator.hold = true;
    await tester.tap(find.text(_translate));
    await tester.pump();
    expect(find.text('Wird übersetzt …'), findsOneWidget);

    harness.translator.release();
    await AppHarness.settle(tester);
    expect(find.text('Wird übersetzt …'), findsNothing);
    expect(_hasField(tester, '180 g Weizenmehl'), isTrue);
  });

  group('Fehler', () {
    testWidgets('abgelehntes Sprachpaket: keine Meldung, alles bleibt', (
      tester,
    ) async {
      await paste(tester, _englishRecipe);
      harness.translator.failure = TranslationFailure.cancelled;
      await tapText(tester, _translate);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text(_translate), findsOneWidget);
      expect(find.text('Wird übersetzt …'), findsNothing);
      expect(_hasField(tester, 'Buttermilk Pancakes'), isTrue);
    });

    testWidgets('nicht unterstützt: kurzer Hinweis, Button verschwindet', (
      tester,
    ) async {
      await paste(tester, _englishRecipe);
      harness.translator.failure = TranslationFailure.unsupported;
      await tapText(tester, _translate);
      expect(
        find.text('Die Übersetzung ist auf diesem Gerät nicht verfügbar.'),
        findsOneWidget,
      );
      expect(find.text(_translate), findsNothing);
      expect(_hasField(tester, 'Buttermilk Pancakes'), isTrue);
    });

    testWidgets('sonstiger Fehler: Meldung, erneut versuchen möglich', (
      tester,
    ) async {
      await paste(tester, _englishRecipe);
      harness.translator.failure = TranslationFailure.failed;
      await tapText(tester, _translate);
      expect(
        find.text(
          'Das Rezept konnte nicht übersetzt werden. Bitte versuche es noch '
          'einmal.',
        ),
        findsOneWidget,
      );
      expect(find.text(_translate), findsOneWidget);
      expect(_hasField(tester, '180 g all-purpose flour'), isTrue);

      harness.translator.failure = null;
      await tapText(tester, _translate);
      expect(_hasField(tester, '180 g Weizenmehl'), isTrue);
    });
  });
}
