import '../../domain/departments.dart';
import '../../domain/shelf_life.dart';

/// Ein Lebensmittel im Vorrat.
class PantryItem {
  const PantryItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.department,
    required this.location,
    required this.note,
    required this.dateKind,
    required this.expiryDate,
    required this.staple,
    required this.restockQuantity,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final double quantity;
  final String unit;
  final Department department;
  final String location;
  final String note;

  /// Art des Datums; bei [DateKind.none] ist [expiryDate] immer `null`.
  final DateKind dateKind;
  final DateTime? expiryDate;

  /// „Immer im Haus“ (Grundvorrat): wird beim Aufbrauchen nicht gelöscht,
  /// sondern auf 0 gesetzt und automatisch auf die Einkaufsliste gesetzt.
  final bool staple;

  /// Zuerst erfasste Menge bzw. Packungsgröße – wird beim Aufbrauchen als
  /// Nachkaufmenge vorgeschlagen.
  final double restockQuantity;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Nachkaufmenge; ältere Einträge ohne Wert fallen auf 1 zurück.
  double get effectiveRestockQuantity =>
      restockQuantity > 0 ? restockQuantity : 1;

  PantryItem copyWith({
    String? name,
    double? quantity,
    String? unit,
    Department? department,
    String? location,
    String? note,
    DateKind? dateKind,
    DateTime? expiryDate,
    bool clearExpiryDate = false,
    bool? staple,
    double? restockQuantity,
  }) {
    final kind = dateKind ?? this.dateKind;
    return PantryItem(
      id: id,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      department: department ?? this.department,
      location: location ?? this.location,
      note: note ?? this.note,
      dateKind: kind,
      expiryDate: kind == DateKind.none || clearExpiryDate
          ? null
          : expiryDate ?? this.expiryDate,
      staple: staple ?? this.staple,
      restockQuantity: restockQuantity ?? this.restockQuantity,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }

  PantryItem withQuantity(double newQuantity) =>
      copyWith(quantity: newQuantity);
}
