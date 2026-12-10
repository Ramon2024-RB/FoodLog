import 'package:foodlog/data/models/pantry_item.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/domain/departments.dart';
import 'package:foodlog/domain/shelf_life.dart';

/// Vorratsartikel für Tests; die ID ist der Name, sofern nicht angegeben.
PantryItem pantryItem(
  String name,
  double quantity,
  String unit, {
  String? id,
  DateKind dateKind = DateKind.none,
  DateTime? date,
  bool staple = false,
  double? restock,
  Department department = Department.other,
  DateTime? createdAt,
}) {
  final created = createdAt ?? DateTime(2026, 1, 1);
  return PantryItem(
    id: id ?? name,
    name: name,
    quantity: quantity,
    unit: unit,
    department: department,
    location: 'Vorratsschrank',
    note: '',
    dateKind: date == null ? DateKind.none : dateKind,
    expiryDate: date,
    staple: staple,
    restockQuantity: restock ?? quantity,
    createdAt: created,
    updatedAt: created,
  );
}

/// Rezept für Tests. Zeilen mit „## “ am Anfang werden zu
/// Zwischenüberschriften.
Recipe recipe(
  List<String> lines, {
  String id = 'r1',
  String title = 'Testrezept',
  int yieldCount = 2,
  YieldUnit yieldUnit = YieldUnit.portions,
}) => Recipe(
  id: id,
  title: title,
  description: '',
  ingredients: [
    for (final line in lines)
      if (line.startsWith('## '))
        IngredientEntry.heading(line.substring(3))
      else
        IngredientEntry.item(line),
  ],
  steps: const [],
  minutes: 20,
  yieldCount: yieldCount,
  yieldUnit: yieldUnit,
  folderIds: const [],
  favorite: false,
);
