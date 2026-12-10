/// Vorratsabzug nach dem Kochen („Gekocht“).
///
/// Erstellt eine Vorschau, welche Vorratsartikel um wie viel verringert
/// werden. Gespeichert wird erst nach Bestätigung über
/// `PantryStorage.applyDeduction`.
library;

import '../data/models/pantry_item.dart';
import '../data/models/recipe.dart';
import 'conversions.dart';
import 'ingredient_matcher.dart';
import 'quantity.dart';
import 'shelf_life.dart';

/// Ein Abzug von einem Vorratsartikel.
class DeductionLine {
  const DeductionLine({
    required this.item,
    required this.amount,
    required this.ingredients,
  });

  final PantryItem item;

  /// Abzuziehende Menge in der Einheit des Vorratsartikels.
  final double amount;

  /// Rezeptzeilen, aus denen der Abzug stammt.
  final List<String> ingredients;

  double get remainingAfter {
    final left = item.quantity - amount;
    return left > 0.0005 ? left : 0;
  }

  /// `true`, wenn der Artikel danach aufgebraucht ist.
  bool get usesUp => remainingAfter <= 0;

  /// Grundvorrat fällt auf 0 und kommt automatisch auf die Einkaufsliste.
  bool get staplesToShopping => usesUp && item.staple;

  String get amountText => Quantities.formatAmount(Amount(amount), item.unit);

  String get remainingText =>
      Quantities.formatAmount(Amount(remainingAfter), item.unit);
}

enum SkipReason {
  notInPantry('Nicht im Vorrat'),
  noAmount('Ohne Mengenangabe'),
  negligible('Kleinstmenge'),
  unitMismatch('Einheit passt nicht'),
  alwaysAvailable('Immer vorhanden');

  const SkipReason(this.label);

  final String label;
}

/// Zutat, die nicht abgezogen wird.
class SkippedIngredient {
  const SkippedIngredient(this.text, this.reason);

  final String text;
  final SkipReason reason;
}

class DeductionPlan {
  const DeductionPlan(this.lines, this.skipped);

  final List<DeductionLine> lines;
  final List<SkippedIngredient> skipped;
}

abstract final class CookingDeduction {
  static const double _epsilon = 0.00001;

  /// Plant den Abzug für [recipe] mit [servings] (in der „Ergibt“-Einheit).
  /// Ware mit überschrittenem Verbrauchsdatum wird nicht verwendet; sonst
  /// wird zuerst ablaufende Ware abgezogen.
  static DeductionPlan plan(
    Recipe recipe,
    int servings,
    List<PantryItem> pantry, {
    DateTime? today,
  }) {
    final day = ShelfLife.dateOnly(today ?? DateTime.now());
    final remaining = {for (final item in pantry) item.id: item.quantity};
    final amounts = <String, double>{};
    final sources = <String, List<String>>{};
    final skipped = <SkippedIngredient>[];

    for (final requirement in IngredientMatcher.requirements(
      recipe,
      servings,
    )) {
      final key = requirement.key;
      if (IngredientMatcher.isAlwaysAvailable(requirement.name)) {
        skipped.add(
          SkippedIngredient(requirement.original, SkipReason.alwaysAvailable),
        );
        continue;
      }
      if (requirement.negligible) {
        skipped.add(
          SkippedIngredient(requirement.original, SkipReason.negligible),
        );
        continue;
      }
      final candidates =
          pantry
              .where((item) => IngredientMatcher.sameIngredient(item, key))
              .where((item) => item.quantity > 0)
              .where((item) => !ShelfLife.isUnsafe(item, day))
              .toList()
            ..sort(ShelfLife.consumeOrder);
      if (candidates.isEmpty) {
        skipped.add(
          SkippedIngredient(requirement.original, SkipReason.notInPantry),
        );
        continue;
      }
      final amount = requirement.amount;
      if (amount == null) {
        skipped.add(
          SkippedIngredient(requirement.original, SkipReason.noAmount),
        );
        continue;
      }
      var needed = amount.maximum;
      var usable = false;
      for (final item in candidates) {
        if (needed <= _epsilon) break;
        final left = remaining[item.id] ?? 0;
        if (left <= _epsilon) continue;
        final neededInItemUnit = IngredientConversions.convert(
          needed,
          requirement.unit,
          item.unit,
          key,
        );
        if (neededInItemUnit == null) continue;
        usable = true;
        final take = neededInItemUnit < left ? neededInItemUnit : left;
        remaining[item.id] = left - take;
        amounts[item.id] = (amounts[item.id] ?? 0) + take;
        (sources[item.id] ??= []).add(requirement.original);
        needed -= needed * take / neededInItemUnit;
      }
      if (!usable) {
        skipped.add(
          SkippedIngredient(requirement.original, SkipReason.unitMismatch),
        );
      }
    }

    final lines =
        [
          for (final item in pantry)
            if ((amounts[item.id] ?? 0) > _epsilon)
              DeductionLine(
                item: item,
                amount: _round(amounts[item.id]!),
                ingredients: sources[item.id]!,
              ),
        ]..sort(
          (a, b) =>
              a.item.name.toLowerCase().compareTo(b.item.name.toLowerCase()),
        );
    return DeductionPlan(lines, skipped);
  }

  static double _round(double value) => (value * 1000).round() / 1000;
}
