import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/shopping_item.dart';
import 'package:foodlog/domain/departments.dart';
import 'package:foodlog/domain/recipe_shopping.dart';

import '../support/fixtures.dart';

final _today = DateTime(2026, 12, 10);

ShoppingItem _item(String name, {bool completed = false}) => ShoppingItem(
  id: name,
  name: name,
  quantity: 100,
  unit: 'g',
  department: Department.other,
  completed: completed,
  createdAt: _today,
  updatedAt: _today,
);

List<RecipeShoppingLine> _all(
  List<String> lines, {
  int servings = 2,
  List<ShoppingItem> shopping = const [],
}) => RecipeShopping.allIngredients(
  recipe: recipe(lines),
  servings: servings,
  shopping: shopping,
  departmentFor: (_) => Department.other,
);

void main() {
  test('alle Zutaten für die eingestellte Menge, zusammengefasst', () {
    final lines = _all([
      '200 g Mehl',
      '## Für den Belag',
      '100 g Mehl',
      '1 Ei',
      '250 ml Milch',
    ], servings: 4);
    final byName = {for (final line in lines) line.name: line};
    // Rezept ergibt 2: alles doppelt, gleiche Zutaten summiert.
    expect(byName['Mehl']!.quantity, 600);
    expect(byName['Mehl']!.unit, 'g');
    expect(byName['Ei']!.quantity, 2);
    expect(byName['Milch']!.quantity, 500);
    expect(byName['Milch']!.quantityText, '500 ml');
    expect(lines.every((line) => line.preselected), isTrue);
  });

  test('Mengen werden auf ganze Einkaufsmengen aufgerundet', () {
    final lines = _all(['3 Eier'], servings: 1);
    expect(lines.single.quantity, 2);
  });

  test('Kleinstmengen sind abgewählt, Wasser fehlt', () {
    final lines = _all([
      '1 Prise Salz',
      'Pfeffer nach Geschmack',
      '500 ml Wasser',
      'Petersilie',
    ]);
    final byName = {for (final line in lines) line.name: line};
    expect(byName.keys, isNot(contains('Wasser')));
    final salt = lines.firstWhere((line) => line.name.contains('Salz'));
    expect(salt.preselected, isFalse);
    expect(salt.subtitle, 'Nach Geschmack');
    expect(salt.toNeed().placeholder, isTrue);
    // Ohne Menge, aber keine Kleinstmenge: bleibt gewählt.
    final parsley = lines.firstWhere((line) => line.name == 'Petersilie');
    expect(parsley.preselected, isTrue);
    expect(parsley.quantityText, isEmpty);
  });

  test('offene Einträge der Liste werden als „wird erhöht“ markiert', () {
    final lines = _all(
      ['200 g Mehl', '100 g Zucker', 'Petersilie'],
      shopping: [
        _item('Mehl'),
        _item('Zucker', completed: true),
        _item('Petersilie'),
      ],
    );
    final byName = {for (final line in lines) line.name: line};
    expect(byName['Mehl']!.subtitle, 'Steht schon drauf – Menge wird erhöht');
    expect(byName['Mehl']!.preselected, isTrue);
    expect(byName['Zucker']!.subtitle, isNull);
    expect(byName['Petersilie']!.subtitle, 'Steht schon drauf');
  });
}
