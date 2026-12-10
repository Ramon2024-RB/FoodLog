import '../../domain/departments.dart';

/// Ein Artikel auf der Einkaufsliste.
///
/// [quantity] 0 bedeutet „ohne Mengenangabe“ (z. B. nur „Milch“).
class ShoppingItem {
  const ShoppingItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.department,
    required this.completed,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final double quantity;
  final String unit;
  final Department department;
  final bool completed;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get hasQuantity => quantity > 0;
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

  /// `true`, wenn die Menge unklar war; der Artikel wird dann ohne
  /// Mengenangabe übernommen.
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
