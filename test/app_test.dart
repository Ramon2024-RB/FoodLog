import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/app_settings.dart';
import 'package:foodlog/data/meal_plan_storage.dart';
import 'package:foodlog/data/models/meal_plan_entry.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/data/pantry_storage.dart';
import 'package:foodlog/data/recipe_storage.dart';
import 'package:foodlog/data/shopping_storage.dart';
import 'package:foodlog/domain/shelf_life.dart';
import 'package:foodlog/features/cooking/cooking_mode_page.dart';
import 'package:foodlog/features/recipes/recipe_editor_sheet.dart';
import 'package:foodlog/widgets/floating_tab_bar.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app_harness.dart';
import 'support/fixtures.dart';

const _tabs = ['Heute', 'Rezepte', 'Vorrat', 'Einkauf', 'Mehr'];

Recipe _curry() => Recipe(
  id: 'curry',
  title: 'Gemüsecurry',
  description: 'Schmeckt auch aufgewärmt.',
  ingredients: const [
    IngredientEntry.item('250 g Reis'),
    IngredientEntry.item('400 ml Kokosmilch'),
  ],
  steps: const [
    'Reis waschen und 10 Minuten kochen.',
    'Kokosmilch zugeben und 5 Min. köcheln lassen.',
  ],
  minutes: 30,
  yieldCount: 2,
  yieldUnit: YieldUnit.portions,
  folderIds: const [],
  favorite: false,
);

Future<void> _seed(AppHarness harness, {bool plan = true}) async {
  await harness.database();
  final recipes = RecipeStorage();
  final pantry = PantryStorage();
  final shopping = ShoppingStorage();
  final mealPlan = MealPlanStorage();
  await recipes.initialize();
  await pantry.initialize();
  await shopping.initialize();
  await mealPlan.initialize();
  final recipe = _curry();
  recipes.saveRecipe(recipe);
  final today = ShelfLife.dateOnly(DateTime.now());
  pantry.save(
    pantryItem(
      'Reis',
      1000,
      'g',
      dateKind: DateKind.bestBefore,
      date: today.add(const Duration(days: 1)),
    ),
  );
  pantry.save(pantryItem('Kokosmilch', 400, 'ml'));
  shopping.add(name: 'Milch', quantity: 1, unit: 'l');
  final bought = shopping.add(name: 'Butter', quantity: 1, unit: 'Packung');
  shopping.setCompleted(bought!.id, true);
  if (plan) mealPlan.assignRecipe(today, MealSlot.dinner, recipe, 2);
}

/// Größte Schriftstufe der Bedienungshilfen auf dem iPhone.
const _largestTextScale = 3.1;

/// Scrollt [scrollable] bis zum Ende und prüft nach jedem Schritt, dass
/// nichts überläuft.
Future<void> _scrollWithoutOverflow(
  WidgetTester tester,
  Finder scrollable,
) async {
  expect(tester.takeException(), isNull);
  for (var i = 0; i < 30; i++) {
    final position = tester.state<ScrollableState>(scrollable).position;
    if (position.pixels >= position.maxScrollExtent) break;
    await tester.drag(scrollable, const Offset(0, -300));
    await AppHarness.settle(tester);
    expect(tester.takeException(), isNull);
  }
}

void main() {
  late AppHarness harness;

  tearDown(() async => harness.dispose());

  testWidgets('App startet auf Deutsch mit fünf Tabs', (tester) async {
    harness = AppHarness.create();
    await tester.runAsync(harness.database);
    await harness.pump(tester);

    final context = tester.element(find.byType(FloatingTabBar));
    expect(Localizations.localeOf(context), const Locale('de', 'DE'));
    expect(MaterialLocalizations.of(context).cancelButtonLabel, 'Abbrechen');
    final bar = find.byType(FloatingTabBar);
    for (final label in _tabs) {
      expect(
        find.descendant(of: bar, matching: find.text(label)),
        findsOneWidget,
      );
    }

    for (final (label, title) in [
      ('Rezepte', 'Noch keine Rezepte'),
      ('Vorrat', 'Dein Vorrat ist leer'),
      ('Einkauf', 'Alles erledigt'),
      ('Mehr', 'Einstellungen'),
    ]) {
      await tester.tap(find.descendant(of: bar, matching: find.text(label)));
      await AppHarness.settle(tester);
      expect(find.text(title), findsOneWidget);
    }
  });

  testWidgets('Heute ohne Daten zeigt die Willkommenskarte', (tester) async {
    final semantics = tester.ensureSemantics();
    harness = AppHarness.create();
    await tester.runAsync(harness.database);
    await harness.pump(tester);

    expect(find.text('Willkommen in deiner Küche'), findsOneWidget);
    expect(find.text('0 von 3'), findsOneWidget);
    expect(find.bySemanticsLabel('0 von 3 Schritten erledigt'), findsOneWidget);
    expect(find.text('Was kochen wir heute?'), findsNothing);
    expect(find.text('Noch frei'), findsNWidgets(2));
    expect(find.text('Planen'), findsNWidgets(2));
    await tester.scrollUntilVisible(find.text('Nichts zu besorgen'), 200);
    expect(find.text('Tippe, um etwas aufzuschreiben.'), findsOneWidget);
    expect(find.text('Läuft bald ab'), findsNothing);
    expect(
      find.textContaining('Leg deine Lieblingsrezepte an'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(find.text('Ausblenden'), -200);

    await tester.tap(find.text('Ausblenden'));
    await AppHarness.settle(tester);
    expect(find.text('Willkommen in deiner Küche'), findsNothing);
    expect(harness.settings.gettingStartedHidden, isTrue);
    // An derselben Stelle erscheint die Hero-Karte (ohne Rezepte: H2).
    expect(find.text('Was kochen wir heute?'), findsOneWidget);
    expect(find.text('Rezept anlegen'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Heute mit Daten zeigt Plan, Ablauf und Einkauf', (tester) async {
    harness = AppHarness.create();
    await tester.runAsync(() => _seed(harness));
    await harness.pump(tester);

    expect(find.text('Alles bereit'), findsOneWidget);
    expect(find.text('Viel Freude beim Kochen!'), findsOneWidget);
    expect(find.text('Gemüsecurry'), findsWidgets);
    expect(find.text('2 Port.'), findsOneWidget);
    // Ohne Hero-Karte hat die geplante Rezeptzeile ihre Aktionszeile.
    expect(find.text('Kochmodus starten'), findsOneWidget);
    expect(find.text('Noch frei'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Läuft bald ab'), 200);
    expect(find.text('Reis'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('1 Artikel offen'), 200);
    expect(find.text('Milch'), findsOneWidget);
  });

  testWidgets('Hero-Karte ersetzt die Buttons der Zielmahlzeit', (
    tester,
  ) async {
    harness = AppHarness.create();
    await tester.runAsync(() async {
      await _seed(harness);
      // Mittag gekocht: Zielmahlzeit ist zu jeder Uhrzeit das Abendessen.
      final plan = MealPlanStorage();
      await plan.initialize();
      final today = ShelfLife.dateOnly(DateTime.now());
      final lunch = plan.assignText(today, MealSlot.lunch, 'Reste');
      plan.setCooked(lunch.id, true);
      await harness.settings.hideGettingStarted();
    });
    await harness.pump(tester);

    expect(find.text('Willkommen in deiner Küche'), findsNothing);
    expect(find.text('Abend · 2 Portionen'), findsOneWidget);
    // Hero-Karte und Zeile „Abend“ zeigen das Rezept, die Buttons aber nur
    // die Hero-Karte.
    expect(find.text('Gemüsecurry'), findsNWidgets(2));
    expect(find.text('Kochmodus starten'), findsOneWidget);
    expect(find.text('Gekocht'), findsNWidgets(2));
  });

  testWidgets('Einstellungen schalten die Darstellung um', (tester) async {
    harness = AppHarness.create();
    await tester.runAsync(harness.database);
    await harness.pump(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(FloatingTabBar),
        matching: find.text('Mehr'),
      ),
    );
    await AppHarness.settle(tester);
    await tester.tap(find.text('Einstellungen'));
    await AppHarness.settle(tester);

    expect(find.text('Darstellung'), findsOneWidget);
    expect(find.text('Werden beim ersten Timer erfragt'), findsOneWidget);
    await tester.tap(find.text('Dunkel'));
    await AppHarness.settle(tester);
    expect(harness.settings.appearance, Appearance.dark);
    expect(
      Theme.of(tester.element(find.text('Darstellung'))).brightness,
      Brightness.dark,
    );

    await tester.scrollUntilVisible(
      find.text('„Zur FoodLog-Einkaufsliste hinzufügen“'),
      200,
    );
    expect(find.text('Siri & Kurzbefehle'), findsOneWidget);
    expect(find.text('„FoodLog-Einkaufsliste öffnen“'), findsOneWidget);
    expect(find.text('Auch: „FoodLog-Einkaufsliste ergänzen“'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('E-Mail schreiben'), 200);
    expect(find.text('support@ramorift.com'), findsOneWidget);
    // Ohne Mail-App (hier: ohne Plattform) wird die Adresse kopiert.
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -300));
    await AppHarness.settle(tester);
    await tester.tap(find.text('E-Mail schreiben'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await AppHarness.settle(tester);
    expect(find.text('Adresse kopiert'), findsOneWidget);
  });

  testWidgets('Kochmodus blättert durch die Schritte und startet Timer', (
    tester,
  ) async {
    harness = AppHarness.create();
    await tester.runAsync(() => _seed(harness));
    await harness.pump(tester);

    await tester.tap(find.text('Kochmodus starten'));
    await AppHarness.settle(tester);

    expect(find.byType(CookingModePage), findsOneWidget);
    expect(find.text('Schritt 1 von 2'), findsOneWidget);
    expect(find.text('Timer 10:00'), findsOneWidget);

    await tester.tap(find.text('Timer 10:00'));
    await AppHarness.settle(tester);
    expect(harness.alerts.prepareCalls, 1);
    expect(find.textContaining('Schritt 1 · '), findsOneWidget);

    await tester.tap(find.text('Weiter'));
    await AppHarness.settle(tester);
    expect(find.text('Schritt 2 von 2'), findsOneWidget);
    expect(find.text('Timer 05:00'), findsOneWidget);
    expect(find.text('Fertig gekocht'), findsOneWidget);

    await tester.tap(find.byTooltip('Zutaten'));
    await AppHarness.settle(tester);
    expect(find.text('250 g Reis'), findsWidgets);
    await tester.tapAt(const Offset(20, 40));
    await AppHarness.settle(tester);

    await tester.tap(find.text('Fertig'));
    await AppHarness.settle(tester);
    expect(find.text('Kochmodus beenden?'), findsOneWidget);
    expect(find.textContaining('Ein Timer läuft noch.'), findsOneWidget);
    await tester.tap(find.text('Beenden'));
    await AppHarness.settle(tester);
    expect(find.byType(CookingModePage), findsNothing);
    // Beim Verlassen werden laufende Timer und Mitteilungen beendet.
    expect(harness.alerts.cancelled, isNotEmpty);
  });

  testWidgets('Kochmodus fragt bei laufendem Timer auch auf Schritt 1', (
    tester,
  ) async {
    harness = AppHarness.create();
    harness.alerts.allow = false;
    await tester.runAsync(() => _seed(harness));
    await harness.pump(tester);

    await tester.tap(find.text('Kochmodus starten'));
    await AppHarness.settle(tester);

    // Ohne Timer schließt „Fertig“ auf Schritt 1 sofort – hier läuft einer.
    await tester.tap(find.text('Timer 10:00'));
    await AppHarness.settle(tester);
    expect(
      find.text(
        'Mitteilungen sind aus – bei gesperrtem Bildschirm kommt kein Alarm.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Einstellungen'));
    await AppHarness.settle(tester);
    expect(harness.alerts.settingsOpened, 1);

    await tester.tap(find.text('Fertig'));
    await AppHarness.settle(tester);
    expect(find.text('Kochmodus beenden?'), findsOneWidget);
    expect(
      find.text(
        'Ein Timer läuft noch. Du kannst das Rezept jederzeit wieder öffnen.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Weiter kochen'));
    await AppHarness.settle(tester);
    expect(find.byType(CookingModePage), findsOneWidget);

    // Zurückwischen fragt ebenfalls.
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).last);
    navigator.maybePop();
    await AppHarness.settle(tester);
    expect(find.text('Kochmodus beenden?'), findsOneWidget);
    await tester.tap(find.text('Beenden'));
    await AppHarness.settle(tester);
    expect(find.byType(CookingModePage), findsNothing);

    // Der Hinweis erscheint nur einmal.
    await tester.tap(find.text('Kochmodus starten'));
    await AppHarness.settle(tester);
    await tester.tap(find.text('Timer 10:00'));
    await AppHarness.settle(tester);
    expect(find.textContaining('Mitteilungen sind aus'), findsNothing);
  });

  testWidgets('Rezept in mehreren Ordnern: Bearbeiten behält alle', (
    tester,
  ) async {
    harness = AppHarness.create();
    await tester.runAsync(() async {
      await _seed(harness);
      final recipes = RecipeStorage();
      await recipes.initialize();
      recipes.saveFolder(
        const RecipeFolder(id: 'f1', name: 'Asiatisch', parentId: null),
      );
      recipes.saveFolder(
        const RecipeFolder(id: 'f2', name: 'Schnell', parentId: null),
      );
      recipes.saveRecipe(_curry().copyWith(folderIds: ['f1', 'f2']));
    });
    await harness.pump(tester);

    await tester.tap(find.text('Rezepte').last);
    await AppHarness.settle(tester);
    // Der Ordner „Schnell“ zeigt das Rezept ebenso wie „Asiatisch“.
    for (final folder in ['Asiatisch', 'Schnell']) {
      await tester.tap(find.text(folder).first);
      await AppHarness.settle(tester);
      expect(find.text('Gemüsecurry'), findsOneWidget);
      Navigator.of(tester.element(find.text('Gemüsecurry'))).pop();
      await AppHarness.settle(tester);
    }

    await tester.tap(find.text('Asiatisch').first);
    await AppHarness.settle(tester);
    await tester.tap(find.text('Gemüsecurry'));
    await AppHarness.settle(tester);
    await tester.tap(find.text('Bearbeiten'));
    await AppHarness.settle(tester);
    expect(find.text('Asiatisch, Schnell'), findsWidgets);
    await tester.enterText(
      find.widgetWithText(TextField, 'Gemüsecurry'),
      'Rotes Gemüsecurry',
    );
    await tester.tap(find.text('Speichern'));
    await AppHarness.settle(tester);

    final recipe = await tester.runAsync(() async {
      final recipes = RecipeStorage();
      await recipes.initialize();
      return recipes.getRecipe('curry');
    });
    expect(recipe!.title, 'Rotes Gemüsecurry');
    expect(recipe.folderIds, ['f1', 'f2']);
  });

  testWidgets('Editor speichert die per Chip gewählte Ergibt-Einheit', (
    tester,
  ) async {
    harness = AppHarness.create();
    await tester.runAsync(() => _seed(harness));
    await harness.pump(tester);

    await tester.tap(find.text('Rezepte').last);
    await AppHarness.settle(tester);
    await tester.tap(find.text('Alle Rezepte'));
    await AppHarness.settle(tester);
    await tester.tap(find.text('Gemüsecurry').last);
    await AppHarness.settle(tester);
    await tester.tap(find.text('Bearbeiten'));
    await AppHarness.settle(tester);

    final tray = find.byKey(const ValueKey('yield-unit-tray'));
    await tester.scrollUntilVisible(
      tray,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await AppHarness.settle(tester);
    expect(find.byType(SegmentedButton<YieldUnit>), findsNothing);
    expect(find.byType(YieldUnitPicker), findsOneWidget);

    await tester.tap(tray);
    await AppHarness.settle(tester);
    await tester.tap(find.text('Speichern'));
    await AppHarness.settle(tester);
    expect(find.textContaining('2 Bleche'), findsWidgets);

    final recipe = await tester.runAsync(() async {
      final recipes = RecipeStorage();
      await recipes.initialize();
      return recipes.getRecipe('curry');
    });
    expect(recipe!.yieldUnit, YieldUnit.tray);
    expect(recipe.yieldText, '2 Bleche');
  });

  testWidgets('Dunkle Darstellung und große Schrift ohne Fehler', (
    tester,
  ) async {
    harness = AppHarness.create(appearance: Appearance.dark);
    await tester.runAsync(() => _seed(harness));
    await harness.pump(tester, textScale: 2);

    final bar = find.byType(FloatingTabBar);
    for (final label in _tabs) {
      await tester.tap(find.descendant(of: bar, matching: find.text(label)));
      await AppHarness.settle(tester);
      expect(tester.takeException(), isNull);
    }
    expect(Theme.of(tester.element(bar)).brightness, Brightness.dark);
  });
  testWidgets('Größte Schrift: Willkommenskarte ohne Überlauf', (tester) async {
    harness = AppHarness.create();
    await tester.runAsync(harness.database);
    await harness.pump(tester, textScale: _largestTextScale);

    expect(find.text('Willkommen in deiner Küche'), findsOneWidget);
    // „0 von 3“ steht über den Fortschritts-Segmenten statt daneben.
    expect(find.text('0 von 3'), findsOneWidget);
    // „Planen“ rutscht unter den Titel der freien Mahlzeit.
    await tester.scrollUntilVisible(find.text('Wochenplan'), 200);
    expect(
      tester.getTopLeft(find.text('Planen').first).dy,
      greaterThan(tester.getBottomLeft(find.text('Noch frei').first).dy),
    );
    await _scrollWithoutOverflow(tester, find.byType(Scrollable).first);
  });

  for (final (name, plan) in [('frei', false), ('geplant', true)]) {
    testWidgets('Größte Schrift: Hero-Karte ($name) ohne Überlauf', (
      tester,
    ) async {
      harness = AppHarness.create();
      await tester.runAsync(() async {
        await _seed(harness, plan: plan);
        await harness.settings.hideGettingStarted();
      });
      await harness.pump(tester, textScale: _largestTextScale);

      expect(find.text('Willkommen in deiner Küche'), findsNothing);
      if (!plan) expect(find.text('Was kochen wir heute?'), findsOneWidget);
      await _scrollWithoutOverflow(tester, find.byType(Scrollable).first);
    });
  }

  testWidgets('Größte Schrift: Hauptbildschirme ohne Überlauf', (tester) async {
    harness = AppHarness.create();
    await tester.runAsync(() => _seed(harness));
    await harness.pump(tester, textScale: _largestTextScale);

    final bar = find.byType(FloatingTabBar);
    for (final label in _tabs) {
      await tester.tap(find.descendant(of: bar, matching: find.text(label)));
      await AppHarness.settle(tester);
      await _scrollWithoutOverflow(tester, find.byType(Scrollable).first);
    }

    await tester.tap(find.descendant(of: bar, matching: find.text('Einkauf')));
    await AppHarness.settle(tester);
    expect(
      find.textContaining('In den Vorrat übernehmen', skipOffstage: false),
      findsOneWidget,
    );

    await tester.tap(find.descendant(of: bar, matching: find.text('Rezepte')));
    await AppHarness.settle(tester);
    await tester.tap(find.text('Gemüsecurry').first);
    await AppHarness.settle(tester);
    expect(find.text('Kochmodus starten'), findsWidgets);
    await _scrollWithoutOverflow(tester, find.byType(Scrollable).first);
  });
}
