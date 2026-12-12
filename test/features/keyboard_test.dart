import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/pantry_storage.dart';
import 'package:foodlog/data/recipe_storage.dart';
import 'package:foodlog/widgets/editor_sheet.dart';
import 'package:foodlog/widgets/floating_tab_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';
import '../support/fixtures.dart';

/// Eingabefeld mit der Beschriftung [label] (Floating Label).
Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label,
  ),
  matching: find.byType(EditableText),
);

EditableText _editable(WidgetTester tester, String label) =>
    tester.widget<EditableText>(_field(label).first);

/// Die Liste des Editor-Sheets (nicht die Zutatenliste darin).
final Finder _editorScrollable = find
    .descendant(of: find.byType(EditorSheet), matching: find.byType(Scrollable))
    .first;

bool _focused(WidgetTester tester, String label) =>
    _editable(tester, label).focusNode.hasFocus;

/// Ob gerade irgendein Textfeld den Fokus hat (Tastatur offen).
bool _anyTextFocused(WidgetTester tester) => tester
    .widgetList<EditableText>(find.byType(EditableText))
    .any((field) => field.focusNode.hasFocus);

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(
      of: find.byType(FloatingTabBar),
      matching: find.text(label),
    ),
  );
  await AppHarness.settle(tester);
}

Future<void> _openNewPantryItem(WidgetTester tester) async {
  await _openTab(tester, 'Vorrat');
  await tester.tap(find.byTooltip('Vorrat hinzufügen'));
  await AppHarness.settle(tester);
}

Future<void> _openRecipeEditor(WidgetTester tester) async {
  await _openTab(tester, 'Rezepte');
  await tester.tap(find.text('Alle Rezepte'));
  await AppHarness.settle(tester);
  await tester.tap(find.text('Gemüsecurry').last);
  await AppHarness.settle(tester);
  await tester.tap(find.text('Bearbeiten'));
  await AppHarness.settle(tester);
}

Future<void> _seedRecipe(AppHarness harness) async {
  await harness.database();
  final recipes = RecipeStorage();
  await recipes.initialize();
  recipes.saveRecipe(
    recipe(['250 g Reis', '400 ml Kokosmilch'], title: 'Gemüsecurry'),
  );
}

void main() {
  late AppHarness harness;

  tearDown(() async => harness.dispose());

  group('Vorrat hinzufügen', () {
    testWidgets('Name hat den Fokus, „Weiter“ springt zur Menge', (
      tester,
    ) async {
      harness = AppHarness.create();
      await tester.runAsync(harness.database);
      await harness.pump(tester);
      await _openNewPantryItem(tester);

      expect(_focused(tester, 'Name'), isTrue);
      expect(_editable(tester, 'Name').textInputAction, TextInputAction.next);
      expect(_editable(tester, 'Menge').textInputAction, TextInputAction.done);

      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
      expect(_focused(tester, 'Menge'), isTrue);

      // „Fertig“ im letzten Feld schließt die Tastatur.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(_anyTextFocused(tester), isFalse);
    });

    testWidgets('Tippen außerhalb schließt die Tastatur', (tester) async {
      harness = AppHarness.create();
      await tester.runAsync(harness.database);
      await harness.pump(tester);
      await _openNewPantryItem(tester);
      expect(_focused(tester, 'Name'), isTrue);

      await tester.tap(find.text('Haltbarkeit'));
      await tester.pump();
      expect(_anyTextFocused(tester), isFalse);

      // Ein Tap ins Feld öffnet sie wieder; Taps auf Bedienelemente lösen
      // trotzdem aus.
      await tester.tap(_field('Name'));
      await tester.pump();
      expect(_focused(tester, 'Name'), isTrue);
      await tester.tap(find.byKey(const ValueKey('segment-Keins')));
      await tester.pumpAndSettle();
      expect(_anyTextFocused(tester), isFalse);
      expect(find.text('Ohne Datum gibt es keine Erinnerung.'), findsOneWidget);
    });

    testWidgets('Ziehen im Formular schließt die Tastatur', (tester) async {
      harness = AppHarness.create();
      await tester.runAsync(harness.database);
      await harness.pump(tester);
      await _openNewPantryItem(tester);
      expect(_focused(tester, 'Name'), isTrue);

      await tester.drag(find.text('Ablage'), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(_anyTextFocused(tester), isFalse);
    });

    testWidgets('Auswahl „Einheit“ schließt die Tastatur dauerhaft', (
      tester,
    ) async {
      harness = AppHarness.create();
      await tester.runAsync(harness.database);
      await harness.pump(tester);
      await _openNewPantryItem(tester);
      expect(_focused(tester, 'Name'), isTrue);

      await tester.tap(find.text('Einheit'));
      await tester.pumpAndSettle();
      expect(_anyTextFocused(tester), isFalse);
      await tester.tap(find.text('g').last);
      await tester.pumpAndSettle();
      // Nach dem Schließen der Auswahl geht die Tastatur nicht wieder auf.
      expect(_anyTextFocused(tester), isFalse);
    });
  });

  group('Rezept-Editor', () {
    testWidgets('neues Rezept: Fokus auf Titel, „Weiter“ zur Zeit', (
      tester,
    ) async {
      harness = AppHarness.create();
      await tester.runAsync(harness.database);
      await harness.pump(tester);
      await _openTab(tester, 'Rezepte');
      await tester.tap(find.byTooltip('Rezept hinzufügen'));
      await AppHarness.settle(tester);
      await tester.tap(find.text('Neues Rezept'));
      await AppHarness.settle(tester);

      expect(_focused(tester, 'Titel'), isTrue);
      expect(_editable(tester, 'Titel').textInputAction, TextInputAction.next);
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
      expect(_focused(tester, 'Zubereitungszeit (Min.)'), isTrue);
    });

    testWidgets('bestehendes Rezept: kein Autofokus, Zutaten-Kette', (
      tester,
    ) async {
      harness = AppHarness.create();
      await tester.runAsync(() => _seedRecipe(harness));
      await harness.pump(tester);
      await _openRecipeEditor(tester);
      expect(_anyTextFocused(tester), isFalse);

      final ingredients = _field('Zutat');
      await tester.scrollUntilVisible(
        find.text('Zutat hinzufügen'),
        200,
        scrollable: _editorScrollable,
      );
      await tester.pumpAndSettle();
      final first = tester.widget<EditableText>(ingredients.first);
      final last = tester.widget<EditableText>(ingredients.last);
      expect(first.textInputAction, TextInputAction.next);
      expect(last.textInputAction, TextInputAction.done);

      await tester.tap(ingredients.first);
      await tester.pump();
      expect(first.focusNode.hasFocus, isTrue);
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
      expect(last.focusNode.hasFocus, isTrue);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(_anyTextFocused(tester), isFalse);
    });

    testWidgets('mehrzeilige Felder behalten den Zeilenumbruch', (
      tester,
    ) async {
      harness = AppHarness.create();
      await tester.runAsync(() => _seedRecipe(harness));
      await harness.pump(tester);
      await _openRecipeEditor(tester);

      await tester.scrollUntilVisible(
        _field('Notizen'),
        200,
        scrollable: _editorScrollable,
      );
      await tester.pumpAndSettle();
      // Ohne eigene Aktion gilt bei mehrzeiligen Feldern der Zeilenumbruch.
      for (final label in ['Schritt 1', 'Notizen']) {
        final field = _editable(tester, label);
        expect(field.textInputAction, isNull);
        expect(field.keyboardType, TextInputType.multiline);
      }
    });

    testWidgets('Tippen außerhalb und Ziehen schließen die Tastatur', (
      tester,
    ) async {
      harness = AppHarness.create();
      await tester.runAsync(() => _seedRecipe(harness));
      await harness.pump(tester);
      await _openRecipeEditor(tester);

      await tester.tap(_field('Titel'));
      await tester.pump();
      expect(_focused(tester, 'Titel'), isTrue);
      await tester.tap(find.text('Ergibt').last);
      await tester.pump();
      expect(_anyTextFocused(tester), isFalse);

      await tester.tap(_field('Titel'));
      await tester.pump();
      expect(_focused(tester, 'Titel'), isTrue);
      await tester.drag(find.text('Ergibt').last, const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(_anyTextFocused(tester), isFalse);
    });
  });

  testWidgets('alle Listen der App schließen die Tastatur beim Ziehen', (
    tester,
  ) async {
    harness = AppHarness.create();
    await tester.runAsync(harness.database);
    await harness.pump(tester);
    for (final tab in ['Heute', 'Rezepte', 'Vorrat', 'Einkauf', 'Mehr']) {
      await _openTab(tester, tab);
      final context = tester.element(find.byType(Scrollable).first);
      expect(
        ScrollConfiguration.of(context).getKeyboardDismissBehavior(context),
        ScrollViewKeyboardDismissBehavior.onDrag,
      );
    }
  });

  testWidgets('„Suche löschen“ lässt die Tastatur offen', (tester) async {
    harness = AppHarness.create();
    await tester.runAsync(() async {
      await harness.database();
      final pantry = PantryStorage();
      await pantry.initialize();
      pantry.save(pantryItem('Reis', 500, 'g'));
    });
    await harness.pump(tester);
    await _openTab(tester, 'Vorrat');

    final search = find.byType(EditableText).first;
    await tester.tap(search);
    await tester.enterText(search, 'Milch');
    await tester.pump();
    await tester.tap(find.byTooltip('Suche löschen'));
    await tester.pump();
    expect(tester.widget<EditableText>(search).controller.text, isEmpty);
    expect(tester.widget<EditableText>(search).focusNode.hasFocus, isTrue);

    // Daneben tippen schließt sie.
    await tester.tap(find.text('Vorrat').first);
    await tester.pump();
    expect(_anyTextFocused(tester), isFalse);
  });
}
