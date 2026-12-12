import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/app/theme/foodlog_theme.dart';
import 'package:foodlog/data/models/meal_plan_entry.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/domain/hero_meal.dart';
import 'package:foodlog/features/home/today_hero_card.dart';
import 'package:foodlog/widgets/cooking_pot_illustration.dart';
import 'package:material_ui/material_ui.dart';

MealPlanEntry _entry({
  MealSlot slot = MealSlot.dinner,
  String? recipeId = 'curry',
  String title = 'Gemüsecurry',
  bool cooked = false,
}) => MealPlanEntry(
  id: 'e1',
  date: DateTime(2026, 12, 10),
  slot: slot,
  recipeId: recipeId,
  title: title,
  servings: 4,
  cooked: cooked,
);

/// Merkt sich, welche Aktion der Karte ausgelöst wurde.
class _Calls {
  final List<String> calls = [];

  VoidCallback call(String name) =>
      () => calls.add(name);
}

Future<_Calls> _pump(
  WidgetTester tester, {
  required HeroMeal meal,
  bool hasRecipes = true,
  YieldUnit yieldUnit = YieldUnit.portions,
  bool dark = false,
  double textScale = 1,
}) async {
  final calls = _Calls();
  tester.view.physicalSize = const Size(1179, 2556);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? FoodLogTheme.dark() : FoodLogTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(393, 852),
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          body: ListView(
            children: [
              TodayHeroCard(
                greeting: 'Guten Abend',
                meal: meal,
                hasRecipes: hasRecipes,
                yieldUnit: yieldUnit,
                onPlan: calls.call('plan'),
                onCreateRecipe: calls.call('recipe'),
                onPlanAhead: calls.call('ahead'),
                onCook: meal.entry == null ? null : calls.call('cook'),
                onCooked: meal.entry == null ? null : calls.call('cooked'),
                onOpen: meal.entry == null ? null : calls.call('open'),
                onActions: meal.entry == null ? null : calls.call('actions'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return calls;
}

void main() {
  testWidgets('geplante Menge in der Einheit des Rezepts', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      meal: HeroMeal(slot: MealSlot.dinner, entry: _entry()),
      yieldUnit: YieldUnit.tray,
    );
    expect(find.text('Abend · 4 Bleche'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Abend, Gemüsecurry, 4 Bleche'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('H1: Zielmahlzeit frei, Rezepte vorhanden', (tester) async {
    final calls = await _pump(
      tester,
      meal: const HeroMeal(slot: MealSlot.lunch, entry: null),
    );

    expect(find.text('Guten Abend'), findsOneWidget);
    expect(find.text('Was kochen wir heute?'), findsOneWidget);
    expect(find.text('Mittag ist noch frei.'), findsOneWidget);
    expect(find.byType(CookingPotIllustration), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.byType(TextButton), findsNothing);

    await tester.tap(find.text('Gericht planen'));
    expect(calls.calls, ['plan']);
  });

  testWidgets('H2: Zielmahlzeit frei, noch keine Rezepte', (tester) async {
    final calls = await _pump(
      tester,
      meal: const HeroMeal(slot: MealSlot.dinner, entry: null),
      hasRecipes: false,
    );

    expect(find.text('Was kochen wir heute?'), findsOneWidget);
    expect(
      find.text('Leg dein erstes Rezept an, dann kannst du es hier planen.'),
      findsOneWidget,
    );
    expect(find.text('Gericht planen'), findsNothing);
    expect(find.byType(FilledButton), findsOneWidget);

    await tester.tap(find.text('Rezept anlegen'));
    expect(calls.calls, ['recipe']);
  });

  testWidgets('H3: Rezept geplant, nicht gekocht', (tester) async {
    final calls = await _pump(
      tester,
      meal: HeroMeal(slot: MealSlot.dinner, entry: _entry()),
    );

    expect(find.text('Gemüsecurry'), findsOneWidget);
    expect(find.text('Abend · 4 Portionen'), findsOneWidget);
    // Ohne Rezeptbild steht der Kochtopf rechts.
    expect(find.byType(CookingPotIllustration), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.byType(TextButton), findsOneWidget);

    await tester.tap(find.text('Kochmodus starten'));
    await tester.tap(find.text('Gekocht'));
    await tester.tap(find.text('Gemüsecurry'));
    await tester.longPress(find.text('Abend · 4 Portionen'));
    expect(calls.calls, ['cook', 'cooked', 'open', 'actions']);
  });

  testWidgets('H3 nennt Mahlzeit, Rezept und Portionen für VoiceOver', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      meal: HeroMeal(slot: MealSlot.dinner, entry: _entry()),
    );

    expect(find.bySemanticsLabel('Guten Abend. Gemüsecurry'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Abend, Gemüsecurry, 4 Portionen'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('H4: Freitext geplant, nicht gekocht', (tester) async {
    final calls = await _pump(
      tester,
      meal: HeroMeal(
        slot: MealSlot.lunch,
        entry: _entry(slot: MealSlot.lunch, recipeId: null, title: 'Reste'),
      ),
    );

    final title = tester.widget<Text>(find.text('Reste'));
    expect(title.style?.fontStyle, FontStyle.italic);
    expect(find.text('Mittag'), findsOneWidget);
    expect(find.text('Kochmodus starten'), findsNothing);
    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.byType(TextButton), findsNothing);

    await tester.tap(find.text('Gekocht'));
    await tester.tap(find.text('Reste'));
    expect(calls.calls, ['cooked', 'actions']);
  });

  testWidgets('H5: Zielmahlzeit gekocht', (tester) async {
    final calls = await _pump(
      tester,
      meal: HeroMeal(slot: MealSlot.dinner, entry: _entry(cooked: true)),
    );

    expect(find.text('Für heute ist gekocht.'), findsOneWidget);
    expect(find.text('Lust, schon für morgen zu planen?'), findsOneWidget);
    expect(find.text('Gemüsecurry'), findsNothing);
    expect(find.byType(FilledButton), findsOneWidget);

    await tester.tap(find.text('Morgen planen'));
    await tester.tap(find.text('Für heute ist gekocht.'));
    expect(calls.calls, ['ahead']);
  });

  testWidgets('dunkel und mit größter Schrift ohne Überlauf', (tester) async {
    for (final meal in [
      const HeroMeal(slot: MealSlot.lunch, entry: null),
      HeroMeal(slot: MealSlot.dinner, entry: _entry()),
      HeroMeal(slot: MealSlot.dinner, entry: _entry(cooked: true)),
    ]) {
      await _pump(tester, meal: meal, dark: true, textScale: 3.1);
      expect(tester.takeException(), isNull);
    }
    // Bei großer Schrift stehen die Buttons untereinander in voller Breite.
    final cook = tester.getSize(find.byType(FilledButton));
    expect(cook.width, greaterThan(300));
  });
}
