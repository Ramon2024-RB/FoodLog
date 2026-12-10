/// Mahlzeit im Essensplan.
enum MealSlot {
  lunch('Mittag'),
  dinner('Abend');

  const MealSlot(this.label);

  final String label;

  static MealSlot fromKey(String? key) => MealSlot.values.firstWhere(
    (slot) => slot.name == key,
    orElse: () => MealSlot.lunch,
  );
}

/// Ein Eintrag im Essensplan: ein Rezept oder ein Freitext („Reste“).
///
/// [title] wird beim Zuweisen gespeichert. Wird das Rezept später gelöscht,
/// ist [recipeId] `null` und der Eintrag bleibt über den Titel lesbar.
class MealPlanEntry {
  const MealPlanEntry({
    required this.id,
    required this.date,
    required this.slot,
    required this.recipeId,
    required this.title,
    required this.servings,
    required this.cooked,
  });

  final String id;

  /// Kalendertag ohne Uhrzeit.
  final DateTime date;
  final MealSlot slot;
  final String? recipeId;
  final String title;
  final int servings;
  final bool cooked;

  bool get hasRecipe => recipeId != null;

  MealPlanEntry copyWith({
    DateTime? date,
    MealSlot? slot,
    int? servings,
    bool? cooked,
  }) => MealPlanEntry(
    id: id,
    date: date ?? this.date,
    slot: slot ?? this.slot,
    recipeId: recipeId,
    title: title,
    servings: servings ?? this.servings,
    cooked: cooked ?? this.cooked,
  );
}
