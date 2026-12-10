/// Ein Artikel auf der Einkaufsliste.
class ShoppingItem {
  const ShoppingItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.completed,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final double quantity;
  final String unit;
  final bool completed;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// Benötigte Menge für die Einkaufsliste, z. B. aus dem Vorratsabgleich.
class ShoppingNeed {
  ShoppingNeed({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.placeholder,
  });

  final String name;
  double quantity;
  final String unit;

  /// `true`, wenn die Menge unklar war und nur ein Platzhalter ist.
  bool placeholder;
}

/// Ergebnis von „fehlende Zutaten zum Einkauf".
class ShoppingMergeResult {
  const ShoppingMergeResult({
    required this.added,
    required this.raised,
    required this.unchanged,
  });

  final int added;
  final int raised;
  final int unchanged;
}
