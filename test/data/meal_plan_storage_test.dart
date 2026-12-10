import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/meal_plan_storage.dart';
import 'package:foodlog/data/models/meal_plan_entry.dart';
import 'package:foodlog/data/recipe_storage.dart';

import '../support/fixtures.dart';
import '../support/temp_database.dart';

final _monday = DateTime(2026, 12, 7);
final _tuesday = DateTime(2026, 12, 8);

void main() {
  late TempDatabase temp;
  late MealPlanStorage plan;
  late RecipeStorage recipes;
  final soup = recipe(['1 l Brühe'], id: 'soup', title: 'Suppe');

  setUp(() async {
    temp = TempDatabase.create();
    plan = MealPlanStorage(opener: temp.opener);
    recipes = RecipeStorage(opener: temp.opener);
    await plan.initialize();
    await recipes.initialize();
    recipes.saveRecipe(soup);
  });

  tearDown(() => temp.dispose());

  test('Rezept und Freitext planen, Platz wird ersetzt', () {
    expect(plan.hasAnyEntry(), isFalse);
    plan.assignRecipe(_monday, MealSlot.lunch, soup, 3);
    plan.assignText(_monday, MealSlot.dinner, ' Reste ');
    plan.assignText(_monday, MealSlot.lunch, 'Auswärts');
    final entries = plan.getEntries(_monday, _monday);
    expect(entries.map((e) => (e.slot, e.title)), [
      (MealSlot.lunch, 'Auswärts'),
      (MealSlot.dinner, 'Reste'),
    ]);
    expect(entries.first.hasRecipe, isFalse);
    expect(plan.hasAnyEntry(), isTrue);
  });

  test('Zeitraum, Portionen und gekocht', () {
    final entry = plan.assignRecipe(_tuesday, MealSlot.dinner, soup, 2);
    plan.assignText(DateTime(2026, 12, 14), MealSlot.lunch, 'Nächste Woche');
    plan.setServings(entry.id, 5);
    plan.setCooked(entry.id, true);
    final week = plan.getEntries(_monday, DateTime(2026, 12, 13));
    expect(week.single.servings, 5);
    expect(week.single.cooked, isTrue);
    expect(week.single.recipeId, 'soup');
    expect(() => plan.setServings(entry.id, 0), throwsArgumentError);
    expect(
      () => plan.assignText(_monday, MealSlot.lunch, '  '),
      throwsArgumentError,
    );
  });

  test('Verschieben auf freien Platz, Ersetzen und Tauschen', () {
    final a = plan.assignText(_monday, MealSlot.lunch, 'A');
    final b = plan.assignText(_tuesday, MealSlot.lunch, 'B');
    expect(plan.isOccupied(a, _tuesday, MealSlot.lunch), isTrue);
    expect(plan.isOccupied(a, _monday, MealSlot.lunch), isFalse);

    plan.move(a, _tuesday, MealSlot.lunch, conflict: MoveConflict.swap);
    var entries = plan.getEntries(_monday, _tuesday);
    expect(entries.map((e) => e.title), ['B', 'A']);

    final movedB = entries.first;
    plan.move(movedB, _tuesday, MealSlot.lunch);
    entries = plan.getEntries(_monday, _tuesday);
    expect(entries.single.title, 'B');
    expect(entries.single.id, b.id);

    plan.move(entries.single, _monday, MealSlot.dinner);
    expect(plan.getEntries(_monday, _monday).single.slot, MealSlot.dinner);
  });

  test('Löschen und Rückgängig', () {
    final entry = plan.assignRecipe(_monday, MealSlot.lunch, soup, 2);
    plan.delete(entry.id);
    expect(plan.getEntries(_monday, _monday), isEmpty);
    expect(plan.restore(entry), isTrue);
    expect(plan.getEntries(_monday, _monday).single.id, entry.id);
    expect(plan.restore(entry), isFalse);
  });

  test('gelöschtes Rezept: Plan-Eintrag bleibt mit Titel lesbar', () async {
    plan.assignRecipe(_monday, MealSlot.lunch, soup, 2);
    await recipes.deleteRecipe('soup');
    final entry = plan.getEntries(_monday, _monday).single;
    expect(entry.recipeId, isNull);
    expect(entry.title, 'Suppe');
  });
}
