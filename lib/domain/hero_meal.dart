/// Zielmahlzeit der Hero-Karte „Was kochen wir heute?“ auf „Heute“.
library;

import '../data/models/meal_plan_entry.dart';
import 'shelf_life.dart';

class HeroMeal {
  const HeroMeal({required this.slot, required this.entry});

  /// Ab dieser Stunde gilt immer das Abendessen als Zielmahlzeit.
  static const int dinnerFromHour = 14;

  /// Mittag oder Abend.
  final MealSlot slot;

  /// Geplanter Eintrag für [slot] am heutigen Tag, sonst `null`.
  final MealPlanEntry? entry;

  /// Vor 14:00 Uhr das Mittagessen, sofern es noch nicht gekocht ist, sonst
  /// das Abendessen. Einträge anderer Tage werden ignoriert.
  static HeroMeal select(DateTime now, List<MealPlanEntry> entries) {
    final today = ShelfLife.dateOnly(now);
    MealPlanEntry? find(MealSlot slot) {
      for (final entry in entries) {
        if (entry.slot == slot && ShelfLife.dateOnly(entry.date) == today) {
          return entry;
        }
      }
      return null;
    }

    final lunch = find(MealSlot.lunch);
    if (now.hour < dinnerFromHour && !(lunch?.cooked ?? false)) {
      return HeroMeal(slot: MealSlot.lunch, entry: lunch);
    }
    return HeroMeal(slot: MealSlot.dinner, entry: find(MealSlot.dinner));
  }
}
