import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/meal_plan_entry.dart';
import 'package:foodlog/data/models/shopping_item.dart';
import 'package:foodlog/domain/departments.dart';
import 'package:foodlog/domain/home_overview.dart';
import 'package:foodlog/domain/shelf_life.dart';

import '../support/fixtures.dart';

final _now = DateTime(2026, 12, 10, 9, 30);

void main() {
  test('stellt alle Datenquellen der Startseite bereit', () {
    final overview = HomeOverview.build(
      now: _now,
      plan: [
        MealPlanEntry(
          id: 'b',
          date: DateTime(2026, 12, 10),
          slot: MealSlot.dinner,
          recipeId: null,
          title: 'Reste',
          servings: 1,
          cooked: false,
        ),
        MealPlanEntry(
          id: 'a',
          date: DateTime(2026, 12, 10),
          slot: MealSlot.lunch,
          recipeId: 'r1',
          title: 'Suppe',
          servings: 2,
          cooked: false,
        ),
        MealPlanEntry(
          id: 'c',
          date: DateTime(2026, 12, 11),
          slot: MealSlot.lunch,
          recipeId: null,
          title: 'Morgen',
          servings: 1,
          cooked: false,
        ),
      ],
      recipes: [
        recipe(['200 g Nudeln'], id: 'ready', title: 'Nudeln'),
        recipe(['200 g Nudeln', '1 Zucchini'], id: 'one', title: 'Auflauf'),
        recipe(['1 Ente', '1 Rotkohl'], id: 'two', title: 'Braten'),
      ],
      pantry: [
        pantryItem('Nudeln', 500, 'g'),
        pantryItem(
          'Milch',
          1,
          'l',
          dateKind: DateKind.bestBefore,
          date: DateTime(2026, 12, 11),
        ),
      ],
      shopping: [
        for (var i = 0; i < 5; i++)
          ShoppingItem(
            id: '$i',
            name: 'Artikel $i',
            quantity: 1,
            unit: 'Stück',
            department: Department.other,
            completed: i == 0,
            createdAt: _now,
            updatedAt: _now,
          ),
      ],
    );
    expect(overview.today.map((e) => e.title), ['Suppe', 'Reste']);
    expect(overview.expiring.single.name, 'Milch');
    expect(overview.cookable.map((m) => m.recipe.title), ['Nudeln', 'Auflauf']);
    expect(overview.cookable.last.missing, 1);
    expect(overview.openShoppingCount, 4);
    expect(overview.firstShoppingItems, hasLength(3));
  });
}
