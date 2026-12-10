/// Ein Lebensmittel im Vorrat.
class PantryItem {
  const PantryItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.category,
    required this.location,
    required this.note,
    required this.bestBefore,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final double quantity;
  final String unit;
  final String category;
  final String location;
  final String note;
  final DateTime? bestBefore;
  final DateTime createdAt;
  final DateTime updatedAt;

  PantryItem withQuantity(double newQuantity) => PantryItem(
    id: id,
    name: name,
    quantity: newQuantity,
    unit: unit,
    category: category,
    location: location,
    note: note,
    bestBefore: bestBefore,
    createdAt: createdAt,
    updatedAt: DateTime.now(),
  );
}
