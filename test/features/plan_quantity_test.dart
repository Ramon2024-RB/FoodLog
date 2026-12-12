import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/meal_plan_storage.dart';
import 'package:foodlog/data/models/meal_plan_entry.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/data/recipe_storage.dart';
import 'package:foodlog/domain/shelf_life.dart';
import 'package:foodlog/features/meal_planner/plan_sheets.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';
import '../support/fixtures.dart';

/// Plant für heute Abend ein Blechrezept (2 Bleche).
Future<void> _seed(AppHarness harness) async {
  await harness.database();
  final recipes = RecipeStorage();
  final plan = MealPlanStorage();
  await recipes.initialize();
  await plan.initialize();
  final pizza = recipe(
    ['500 g Mehl'],
    id: 'pizza',
    title: 'Blechpizza',
    yieldUnit: YieldUnit.tray,
  );
  recipes.saveRecipe(pizza);
  plan.assignRecipe(
    ShelfLife.dateOnly(DateTime.now()),
    MealSlot.dinner,
    pizza,
    2,
  );
}

void main() {
  late AppHarness harness;

  tearDown(() async => harness.dispose());

  testWidgets('„Menge ändern“ statt „Portionen ändern“, passend zu Blechen', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    harness = AppHarness.create();
    await tester.runAsync(() => _seed(harness));
    await harness.pump(tester);

    await tester.scrollUntilVisible(
      find.text('2 Bleche'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await AppHarness.settle(tester);
    await tester.longPress(find.text('2 Bleche'));
    await AppHarness.settle(tester);
    expect(find.text('Menge ändern'), findsOneWidget);
    expect(find.text('Portionen ändern'), findsNothing);
    // Waage statt Personen: passt zu jeder Einheit.
    final action = find.ancestor(
      of: find.text('Menge ändern'),
      matching: find.byType(ListTile),
    );
    expect(
      find.descendant(of: action, matching: find.byIcon(Icons.scale_rounded)),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.people_rounded), findsNothing);

    await tester.tap(find.text('Menge ändern'));
    await AppHarness.settle(tester);
    final dialog = find.byType(AlertDialog);
    expect(
      find.descendant(of: dialog, matching: find.text('Menge ändern')),
      findsOneWidget,
    );
    final stepper = find.byType(ServingsStepper);
    expect(
      find.descendant(of: stepper, matching: find.text('Menge')),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(stepper),
      isSemantics(label: 'Menge', value: '2 Bleche'),
    );
    semantics.dispose();
  });
}
