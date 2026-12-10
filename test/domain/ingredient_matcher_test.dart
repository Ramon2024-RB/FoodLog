import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/pantry_item.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/domain/ingredient_matcher.dart';

Recipe _recipe(List<String> ingredients, {int servings = 2}) => Recipe(
  id: 'r1',
  title: 'Testrezept',
  description: '',
  ingredients: ingredients,
  steps: const [],
  minutes: 20,
  servings: servings,
  folderIds: const [],
  favorite: false,
);

PantryItem _pantry(
  String name,
  double quantity,
  String unit, {
  DateTime? bestBefore,
}) {
  final created = DateTime(2026, 1, 1);
  return PantryItem(
    id: name,
    name: name,
    quantity: quantity,
    unit: unit,
    category: 'Sonstiges',
    location: 'Vorratsschrank',
    note: '',
    bestBefore: bestBefore,
    createdAt: created,
    updatedAt: created,
  );
}

final _today = DateTime(2026, 6, 15);

void main() {
  test(
    'ausreichender Vorrat in anderer Gewichtseinheit gilt als vorhanden',
    () {
      final match = IngredientMatcher.match(
        _recipe(['500 g Mehl']),
        [_pantry('Mehl', 1, 'kg')],
        2,
        today: _today,
      );
      expect(match.ingredients.single.state, IngredientState.available);
      expect(match.ready, isTrue);
    },
  );

  test('zu wenig Vorrat ergibt Fehlmenge in Basiseinheit', () {
    final match = IngredientMatcher.match(
      _recipe(['500 g Mehl']),
      [_pantry('Mehl', 200, 'g')],
      2,
      today: _today,
    );
    final result = match.ingredients.single;
    expect(result.state, IngredientState.insufficient);
    expect(result.shortfall!.value, 300);
    expect(result.note, 'Es fehlen 300 g');
  });

  test('Portionen werden beim Abgleich berücksichtigt (auch Brüche)', () {
    final match = IngredientMatcher.match(
      _recipe(['1/2 l Milch'], servings: 2),
      [_pantry('Milch', 600, 'ml')],
      4,
      today: _today,
    );
    expect(match.ingredients.single.state, IngredientState.insufficient);
    expect(match.ingredients.single.shortfall!.value, closeTo(400, 1e-9));
  });

  test('Knoblauchzehen werden nicht mit Knollen verrechnet', () {
    final match = IngredientMatcher.match(
      _recipe(['2 Zehen Knoblauch', '3 Knoblauchzehen']),
      [_pantry('Knoblauch', 1, 'Stück')],
      2,
      today: _today,
    );
    for (final result in match.ingredients) {
      expect(result.requirement.unit, 'Zehe');
      expect(result.state, IngredientState.verify);
    }
  });

  test('Zehen im Vorrat werden mit Zehen im Rezept verglichen', () {
    final match = IngredientMatcher.match(
      _recipe(['2 Zehen Knoblauch']),
      [_pantry('Knoblauch', 5, 'Zehe')],
      2,
      today: _today,
    );
    expect(match.ingredients.single.state, IngredientState.available);
  });

  test('gleiche Vorratsmenge wird nicht doppelt gezählt', () {
    final match = IngredientMatcher.match(
      _recipe(['2 Eier', '2 Eier']),
      [_pantry('Eier', 3, 'Stück')],
      2,
      today: _today,
    );
    expect(match.ingredients.first.state, IngredientState.available);
    expect(match.ingredients.last.state, IngredientState.insufficient);
  });

  test('überschrittenes MHD führt zu „bitte prüfen"', () {
    final match = IngredientMatcher.match(
      _recipe(['200 ml Sahne']),
      [_pantry('Sahne', 500, 'ml', bestBefore: DateTime(2026, 6, 1))],
      2,
      today: _today,
    );
    expect(match.ingredients.single.state, IngredientState.verify);
  });

  test('Spannen: für den Abgleich zählt die größere Menge', () {
    final match = IngredientMatcher.match(
      _recipe(['1-2 Zwiebeln']),
      [_pantry('Zwiebel', 1, 'Stück')],
      2,
      today: _today,
    );
    final result = match.ingredients.single;
    expect(result.state, IngredientState.insufficient);
    expect(result.displayNeeded, '1–2 Stück Zwiebeln');
  });

  group('shoppingNeeds', () {
    test('fasst gleiche Zutaten zusammen und rundet auf', () {
      final match = IngredientMatcher.match(
        _recipe(['100,4 g Zucker', '50 g Zucker', '1 Prise Salz']),
        const [],
        2,
        today: _today,
      );
      final needs = match.shoppingNeeds();
      expect(needs, hasLength(2));
      final sugar = needs.firstWhere((need) => need.name == 'Zucker');
      expect(sugar.quantity, 151);
      expect(sugar.unit, 'g');
      expect(sugar.placeholder, isFalse);
      final salt = needs.firstWhere((need) => need.name == 'Salz');
      expect(salt.quantity, 1);
      expect(salt.unit, 'Stück');
      expect(salt.placeholder, isTrue);
    });
  });
}
