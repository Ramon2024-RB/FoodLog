import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/meal_plan_entry.dart';
import 'package:foodlog/domain/hero_meal.dart';

MealPlanEntry _entry(
  MealSlot slot, {
  String? recipeId = 'r1',
  String title = 'Gemüsecurry',
  bool cooked = false,
  DateTime? date,
}) => MealPlanEntry(
  id: '${slot.name}-$title',
  date: date ?? DateTime(2026, 12, 10),
  slot: slot,
  recipeId: recipeId,
  title: title,
  servings: 4,
  cooked: cooked,
);

DateTime _at(int hour, int minute) => DateTime(2026, 12, 10, hour, minute);

void main() {
  test('ohne Einträge vor 14 Uhr Mittag, ab 14 Uhr Abend', () {
    final before = HeroMeal.select(_at(13, 59), const []);
    expect(before.slot, MealSlot.lunch);
    expect(before.entry, isNull);

    final after = HeroMeal.select(_at(14, 0), const []);
    expect(after.slot, MealSlot.dinner);
    expect(after.entry, isNull);
  });

  test('um 13:59 das geplante Mittagessen, um 14:00 das Abendessen', () {
    final lunch = _entry(MealSlot.lunch, title: 'Suppe');
    final dinner = _entry(MealSlot.dinner);

    expect(HeroMeal.select(_at(13, 59), [dinner, lunch]).entry, lunch);
    final after = HeroMeal.select(_at(14, 0), [lunch, dinner]);
    expect(after.slot, MealSlot.dinner);
    expect(after.entry, dinner);
  });

  test('ungekochtes Mittagessen bleibt ab 14 Uhr nicht Zielmahlzeit', () {
    final lunch = _entry(MealSlot.lunch, title: 'Suppe');
    final result = HeroMeal.select(_at(15, 0), [lunch]);
    expect(result.slot, MealSlot.dinner);
    expect(result.entry, isNull);
  });

  test('gekochtes Mittagessen: schon vormittags das Abendessen', () {
    final lunch = _entry(MealSlot.lunch, title: 'Suppe', cooked: true);
    final dinner = _entry(MealSlot.dinner);
    final result = HeroMeal.select(_at(9, 0), [lunch, dinner]);
    expect(result.slot, MealSlot.dinner);
    expect(result.entry, dinner);
  });

  test('Freitext zählt als geplante Mahlzeit', () {
    final lunch = _entry(MealSlot.lunch, recipeId: null, title: 'Reste');
    final result = HeroMeal.select(_at(12, 0), [lunch]);
    expect(result.slot, MealSlot.lunch);
    expect(result.entry, lunch);
    expect(result.entry!.hasRecipe, isFalse);
  });

  test('gekochtes Abendessen bleibt Zielmahlzeit', () {
    final dinner = _entry(MealSlot.dinner, cooked: true);
    final result = HeroMeal.select(_at(19, 0), [dinner]);
    expect(result.slot, MealSlot.dinner);
    expect(result.entry!.cooked, isTrue);
  });

  test('Einträge anderer Tage werden ignoriert', () {
    final tomorrow = _entry(MealSlot.lunch, date: DateTime(2026, 12, 11));
    final result = HeroMeal.select(_at(10, 0), [tomorrow]);
    expect(result.slot, MealSlot.lunch);
    expect(result.entry, isNull);
  });
}
