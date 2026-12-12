import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/app/theme/foodlog_theme.dart';
import 'package:foodlog/data/models/meal_plan_entry.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/features/meal_planner/plan_widgets.dart';
import 'package:material_ui/material_ui.dart';

MealPlanEntry _entry(int servings) => MealPlanEntry(
  id: 'e1',
  date: DateTime(2026, 12, 10),
  slot: MealSlot.dinner,
  recipeId: 'blech',
  title: 'Pflaumenkuchen',
  servings: servings,
  cooked: false,
);

Future<void> _pump(
  WidgetTester tester, {
  required int servings,
  YieldUnit? yieldUnit,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: FoodLogTheme.light(),
      home: Scaffold(
        body: yieldUnit == null
            ? PlanSlotRow(
                slot: MealSlot.dinner,
                entry: _entry(servings),
                addLabel: 'Abend planen',
                onAdd: () {},
              )
            : PlanSlotRow(
                slot: MealSlot.dinner,
                entry: _entry(servings),
                yieldUnit: yieldUnit,
                addLabel: 'Abend planen',
                onAdd: () {},
              ),
      ),
    ),
  );
}

void main() {
  testWidgets('Plan zeigt die Menge in der Einheit des Rezepts', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, servings: 1, yieldUnit: YieldUnit.tray);
    expect(find.text('1 Blech'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Pflaumenkuchen, 1 Blech')),
      findsOneWidget,
    );

    await _pump(tester, servings: 3, yieldUnit: YieldUnit.bread);
    expect(find.text('3 Brote'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('ohne Einheit bleiben es Portionen', (tester) async {
    await _pump(tester, servings: 2);
    expect(find.text('2 Port.'), findsOneWidget);
  });
}
