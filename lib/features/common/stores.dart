import '../../data/meal_plan_storage.dart';
import '../../data/pantry_storage.dart';
import '../../data/recipe_storage.dart';
import '../../data/shopping_storage.dart';

/// Alle Speicherklassen der App, gemeinsam geöffnet.
class Stores {
  final RecipeStorage recipes = RecipeStorage();
  final PantryStorage pantry = PantryStorage();
  final ShoppingStorage shopping = ShoppingStorage();
  final MealPlanStorage plan = MealPlanStorage();

  Future<void> open() async {
    await recipes.initialize();
    await pantry.initialize();
    await shopping.initialize();
    await plan.initialize();
  }
}
