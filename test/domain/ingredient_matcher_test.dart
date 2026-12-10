import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/pantry_item.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/domain/ingredient_matcher.dart';
import 'package:foodlog/domain/shelf_life.dart';

import '../support/fixtures.dart';

Recipe _recipe(List<String> ingredients, {int servings = 2}) =>
    recipe(ingredients, yieldCount: servings);

PantryItem _pantry(
  String name,
  double quantity,
  String unit, {
  DateTime? bestBefore,
}) => pantryItem(
  name,
  quantity,
  unit,
  dateKind: DateKind.bestBefore,
  date: bestBefore,
);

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

  group('Verbrauchsdatum und Grundvorrat', () {
    test('überschrittenes Verbrauchsdatum zählt als nicht vorhanden', () {
      final match = IngredientMatcher.match(
        _recipe(['500 g Hackfleisch']),
        [
          pantryItem(
            'Rinderhack',
            500,
            'g',
            dateKind: DateKind.useBy,
            date: DateTime(2026, 6, 14),
          ),
        ],
        2,
        today: _today,
      );
      final result = match.ingredients.single;
      expect(result.state, IngredientState.missing);
      expect(result.note, contains('Verbrauchsdatum'));
      expect(result.shortfall!.value, 500);
    });

    test('Verbrauchsdatum heute gilt noch als vorhanden', () {
      final match = IngredientMatcher.match(
        _recipe(['500 g Hackfleisch']),
        [pantryItem('Hack', 500, 'g', dateKind: DateKind.useBy, date: _today)],
        2,
        today: _today,
      );
      expect(match.ingredients.single.state, IngredientState.available);
    });

    test('Grundvorrat gilt immer als vorhanden, auch aufgebraucht', () {
      final match = IngredientMatcher.match(
        _recipe(['2 EL Olivenöl', '1 TL Salz']),
        [
          pantryItem('Öl', 0, 'ml', staple: true),
          pantryItem('Salz', 0, 'g', staple: true),
        ],
        2,
        today: _today,
      );
      expect(
        match.ingredients.map((r) => r.state),
        everyElement(IngredientState.available),
      );
      expect(match.ready, isTrue);
    });

    test('„nach Geschmack“, Prise und Wasser fehlen nie', () {
      final match = IngredientMatcher.match(
        _recipe(['Salz nach Geschmack', '1 Prise Zucker', '200 ml Wasser']),
        const [],
        2,
        today: _today,
      );
      expect(
        match.ingredients.map((r) => r.state),
        everyElement(IngredientState.assumed),
      );
      expect(match.missing, 0);
      expect(match.ready, isTrue);
      expect(match.shoppingNeeds(), isEmpty);
    });
  });

  group('Umrechnung und Synonyme', () {
    test('Synonyme und Plural werden erkannt', () {
      final match = IngredientMatcher.match(
        _recipe(['200 ml Schlagsahne', '2 große rote Zwiebeln', '1 Porree']),
        [
          pantryItem('Sahne', 250, 'ml'),
          pantryItem('Zwiebeln', 3, 'Stück'),
          pantryItem('Lauch', 1, 'Stück'),
        ],
        2,
        today: _today,
      );
      expect(match.ingredients[0].state, IngredientState.available);
      expect(match.ingredients[1].state, IngredientState.available);
      expect(match.ingredients[2].state, IngredientState.available);
    });

    test('EL Mehl wird mit Gramm im Vorrat verglichen', () {
      final match = IngredientMatcher.match(
        _recipe(['3 EL Mehl']),
        [pantryItem('Weizenmehl Type 405', 25, 'g')],
        2,
        today: _today,
      );
      final result = match.ingredients.single;
      expect(result.state, IngredientState.insufficient);
      expect(result.shortfall!.value, closeTo(5, 1e-9));
      expect(result.shortfall!.unit, 'g');
    });

    test('Eier in Gramm werden mit Stück im Vorrat verglichen', () {
      final match = IngredientMatcher.match(
        _recipe(['120 g Ei', '2 Eigelb']),
        [pantryItem('Eier', 4, 'Stück')],
        2,
        today: _today,
      );
      expect(
        match.ingredients.map((r) => r.state),
        everyElement(IngredientState.available),
      );
    });

    test('Zwischenüberschriften werden ignoriert und Ergibt skaliert', () {
      final match = IngredientMatcher.match(
        recipe(
          ['## Teig', '200 g Mehl', '## Füllung', '100 g Quark'],
          yieldCount: 12,
          yieldUnit: YieldUnit.pieces,
        ),
        [pantryItem('Mehl', 1, 'kg')],
        24,
        today: _today,
      );
      expect(match.ingredients, hasLength(2));
      expect(match.ingredients.first.displayNeeded, '400 g Mehl');
      expect(match.ingredients.last.shortfall!.value, 200);
    });
  });

  group('shoppingNeeds', () {
    test('fasst gleiche Zutaten zusammen und rundet auf', () {
      final match = IngredientMatcher.match(
        _recipe(['100,4 g Zucker', '50 g Zucker', 'Petersilie']),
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
      final parsley = needs.firstWhere((need) => need.name == 'Petersilie');
      expect(parsley.quantity, 0);
      expect(parsley.placeholder, isTrue);
    });
  });
}
