import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/pantry_item.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/data/pantry_storage.dart';
import 'package:foodlog/data/recipe_storage.dart';
import 'package:foodlog/data/shopping_storage.dart';
import 'package:foodlog/features/meal_planner/plan_sheets.dart';
import 'package:foodlog/widgets/editor_sheet.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';
import '../support/fixtures.dart';

/// Legt Rezepte und Vorrat an.
Future<void> _seed(
  AppHarness harness, {
  required List<Recipe> recipes,
  List<PantryItem> pantry = const [],
}) async {
  await harness.database();
  final recipeStorage = RecipeStorage();
  final pantryStorage = PantryStorage();
  await recipeStorage.initialize();
  await pantryStorage.initialize();
  for (final recipe in recipes) {
    recipeStorage.saveRecipe(recipe);
  }
  for (final item in pantry) {
    pantryStorage.save(item);
  }
  await harness.settings.hideGettingStarted();
}

final _recipes = [
  recipe(['200 g Nudeln', '2 Tomaten'], id: 'a', title: 'Tomatennudeln'),
  recipe(['200 g Nudeln', '100 ml Sahne'], id: 'b', title: 'Sahnenudeln'),
  recipe(
    ['1 Kürbis', '1 Zwiebel', '500 ml Brühe', '100 ml Sahne'],
    id: 'c',
    title: 'Kürbissuppe',
  ),
  recipe(
    ['200 g Nudeln', '1 Zucchini', '1 Paprika', '100 g Feta'],
    id: 'd',
    title: 'Gemüsepfanne',
  ),
];

final _pantry = [
  pantryItem('Nudeln', 500, 'g'),
  pantryItem('Tomaten', 6, 'Stück'),
];

Future<void> _openRecipesTab(WidgetTester tester) async {
  await tester.tap(find.text('Rezepte').last);
  await AppHarness.settle(tester);
}

void main() {
  late AppHarness harness;

  tearDown(() async => harness.dispose());

  testWidgets('Rezepte zeigen den Einstieg „Was kann ich kochen?“', (
    tester,
  ) async {
    harness = AppHarness.create();
    await tester.runAsync(
      () => _seed(harness, recipes: _recipes, pantry: _pantry),
    );
    await harness.pump(tester);
    await _openRecipesTab(tester);

    expect(find.text('Was kann ich kochen?'), findsOneWidget);
    expect(find.text('1 Rezept mit allem da'), findsOneWidget);
    // Suche und Ordner bleiben erhalten.
    expect(find.text('Rezepte oder Zutaten suchen'), findsOneWidget);
    expect(find.text('Ordner'), findsOneWidget);

    // Bei einer Suche tritt der Einstieg zurück.
    await tester.enterText(find.byType(TextField), 'Kürbis');
    await AppHarness.settle(tester);
    expect(find.text('Was kann ich kochen?'), findsNothing);
    await tester.enterText(find.byType(TextField), '');
    await AppHarness.settle(tester);

    await tester.tap(find.text('Was kann ich kochen?'));
    await AppHarness.settle(tester);
    expect(find.text('Alles da'), findsWidgets);
    expect(find.text('Tomatennudeln'), findsOneWidget);
  });

  testWidgets('ohne Rezepte kein Einstieg, ohne Vorrat ein Hinweis', (
    tester,
  ) async {
    harness = AppHarness.create();
    await tester.runAsync(() async {
      await _seed(harness, recipes: const []);
      final recipes = RecipeStorage();
      await recipes.initialize();
      recipes.saveFolder(
        const RecipeFolder(id: 'f1', name: 'Schnell', parentId: null),
      );
    });
    await harness.pump(tester);
    await _openRecipesTab(tester);
    expect(find.text('Schnell'), findsOneWidget);
    expect(find.text('Was kann ich kochen?'), findsNothing);

    // Mit Rezept, aber ohne Vorrat.
    await tester.runAsync(() async {
      final recipes = RecipeStorage();
      await recipes.initialize();
      recipes.saveRecipe(_recipes.first);
    });
    await AppHarness.settle(tester);
    expect(find.text('Was kann ich kochen?'), findsOneWidget);
    expect(
      find.text('Erfasse deinen Vorrat, dann siehst du es hier.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Was kann ich kochen?'));
    await AppHarness.settle(tester);
    expect(find.text('Noch kein Vorrat'), findsOneWidget);
    await tester.tap(find.text('Zum Vorrat'));
    await AppHarness.settle(tester);
    expect(find.text('Dein Vorrat ist leer'), findsOneWidget);
  });

  testWidgets('„Dafür fehlt mehr“ ist eingeklappt und sortiert', (
    tester,
  ) async {
    harness = AppHarness.create();
    await tester.runAsync(
      () => _seed(harness, recipes: _recipes, pantry: _pantry),
    );
    await harness.pump(tester);
    await _openRecipesTab(tester);
    await tester.tap(find.text('Was kann ich kochen?'));
    await AppHarness.settle(tester);

    expect(find.text('Alles da'), findsWidgets);
    expect(find.text('Fast alles da'), findsOneWidget);
    expect(find.text('Fehlt: Sahne'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Dafür fehlt mehr (2)'), 200);
    expect(find.text('Kürbissuppe'), findsNothing);

    await tester.tap(find.byTooltip('Aufklappen'));
    await AppHarness.settle(tester);
    await tester.scrollUntilVisible(find.text('Kürbissuppe'), 200);
    expect(find.text('3 Zutaten fehlen'), findsOneWidget);
    expect(find.text('4 Zutaten fehlen'), findsOneWidget);
    // Weniger Fehlendes zuerst.
    expect(
      tester.getTopLeft(find.text('Gemüsepfanne')).dy,
      lessThan(tester.getTopLeft(find.text('Kürbissuppe')).dy),
    );
    expect(find.text('Fehlendes einkaufen'), findsNWidgets(3));
    expect(
      find.bySemanticsLabel('Fehlendes auf die Einkaufsliste setzen'),
      findsNWidgets(3),
    );

    await tester.tap(find.text('Fehlendes einkaufen').last);
    await AppHarness.settle(tester);
    expect(find.text('Hinzufügen (4)'), findsOneWidget);
    await tester.tap(find.text('Hinzufügen (4)'));
    await AppHarness.settle(tester);
    final names = await tester.runAsync(() async {
      final shopping = ShoppingStorage();
      await shopping.initialize();
      return shopping.getItems().map((item) => item.name).toSet();
    });
    expect(names, {'Kürbis', 'Zwiebel', 'Brühe', 'Sahne'});
  });

  testWidgets('ohne bessere Treffer ist „Dafür fehlt mehr“ offen', (
    tester,
  ) async {
    harness = AppHarness.create();
    await tester.runAsync(
      () => _seed(harness, recipes: [_recipes[2]], pantry: _pantry),
    );
    await harness.pump(tester);
    await _openRecipesTab(tester);
    expect(find.text('Sieh nach, was dir noch fehlt'), findsOneWidget);
    await tester.tap(find.text('Was kann ich kochen?'));
    await AppHarness.settle(tester);
    expect(find.text('Dafür fehlt mehr (1)'), findsOneWidget);
    expect(find.text('Kürbissuppe'), findsOneWidget);
  });

  testWidgets('Rezeptdetail: alle Zutaten für die eingestellte Menge', (
    tester,
  ) async {
    harness = AppHarness.create();
    await tester.runAsync(() async {
      await _seed(
        harness,
        recipes: [
          recipe(
            ['200 g Nudeln', '2 Tomaten', '1 Prise Salz'],
            id: 'a',
            title: 'Tomatennudeln',
          ),
        ],
        pantry: _pantry,
      );
      final shopping = ShoppingStorage();
      await shopping.initialize();
      shopping.add(name: 'Nudeln', quantity: 500, unit: 'g');
    });
    await harness.pump(tester);
    await _openRecipesTab(tester);
    await tester.tap(find.text('Tomatennudeln'));
    await AppHarness.settle(tester);

    // Alles da: nur „Alle Zutaten“.
    expect(find.text('Fehlendes auf die Einkaufsliste'), findsNothing);
    final increase = find.descendant(
      of: find.byType(ServingsStepper),
      matching: find.byIcon(Icons.add_rounded),
    );
    await tester.tap(increase);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(increase);
    await AppHarness.settle(tester);
    expect(find.text('4 Portionen'), findsOneWidget);

    final allLink = find.text('Alle Zutaten auf die Einkaufsliste');
    await tester.scrollUntilVisible(allLink, 200);
    await tester.tap(allLink);
    await AppHarness.settle(tester);
    expect(find.text('Alle Zutaten'), findsOneWidget);
    expect(find.text('Für 4 Portionen'), findsOneWidget);
    Finder inSheet(String text) => find.descendant(
      of: find.byType(EditorSheet),
      matching: find.text(text),
    );
    expect(inSheet('400 g'), findsOneWidget);
    expect(inSheet('4 Stück'), findsOneWidget);
    expect(find.text('Steht drauf – wird erhöht'), findsOneWidget);
    expect(find.text('Nach Geschmack'), findsOneWidget);
    // Salz ist vorab abgewählt.
    expect(find.text('Hinzufügen (2)'), findsOneWidget);
    await tester.tap(find.text('Hinzufügen (2)'));
    await AppHarness.settle(tester);
    expect(find.text('2 Artikel hinzugefügt'), findsOneWidget);

    final items = await tester.runAsync(() async {
      final shopping = ShoppingStorage();
      await shopping.initialize();
      return {for (final item in shopping.getItems()) item.name: item};
    });
    expect(items!.keys.toSet(), {'Nudeln', 'Tomaten'});
    // Vorhandene 500 g plus 400 g.
    expect(items['Nudeln']!.quantity, 900);
    expect(items['Tomaten']!.quantity, 4);
  });

  testWidgets('Rezeptdetail: bei Fehlendem beide Aktionen', (tester) async {
    harness = AppHarness.create();
    await tester.runAsync(
      () => _seed(harness, recipes: [_recipes[1]], pantry: _pantry),
    );
    await harness.pump(tester);
    await _openRecipesTab(tester);
    await tester.tap(find.text('Sahnenudeln'));
    await AppHarness.settle(tester);
    final missing = find.text('Fehlendes auf die Einkaufsliste');
    await tester.scrollUntilVisible(missing, 200);
    expect(find.text('Alle Zutaten auf die Einkaufsliste'), findsOneWidget);
    await tester.tap(missing);
    await AppHarness.settle(tester);
    expect(find.text('Hinzufügen (1)'), findsOneWidget);
  });

  testWidgets('Rezeptdetail: Namen stehen bündig, Mengen brechen nicht um', (
    tester,
  ) async {
    harness = AppHarness.create();
    await tester.runAsync(
      () => _seed(
        harness,
        recipes: [
          recipe(
            [
              '200 g Nudeln',
              '1 Prise Salz',
              '2 Packungen Mozzarella',
              '1 Zwiebel',
            ],
            id: 'a',
            title: 'Auflauf',
          ),
        ],
        pantry: _pantry,
      ),
    );
    await harness.pump(tester);
    await _openRecipesTab(tester);
    await tester.tap(find.text('Auflauf'));
    await AppHarness.settle(tester);

    // Mit Status (Nudeln), ohne Status (Salz) und mit langer Menge: Alle
    // Namen beginnen in derselben Spalte.
    final left = tester.getTopLeft(find.text('Nudeln')).dx;
    for (final name in ['Salz', 'Mozzarella', 'Zwiebel']) {
      expect(tester.getTopLeft(find.text(name)).dx, left, reason: name);
    }
    // Die längste Menge steht in einer Zeile.
    final amount = find.text('2 Packungen');
    expect(amount, findsOneWidget);
    expect(
      tester.getSize(amount).height,
      lessThan(tester.getSize(find.text('200 g')).height * 1.5),
    );
    expect(tester.getTopRight(amount).dx, lessThanOrEqualTo(left));
  });
}
