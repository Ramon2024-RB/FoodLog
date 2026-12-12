import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/domain/cook_suggestions.dart';
import 'package:foodlog/domain/shelf_life.dart';
import 'package:foodlog/features/cooking/cook_suggestions_page.dart';

import '../support/fixtures.dart';

final _today = DateTime(2026, 12, 10);

void main() {
  final pantry = [
    pantryItem('Nudeln', 500, 'g'),
    pantryItem('Tomaten', 6, 'Stück'),
  ];

  test('teilt Rezepte in drei Gruppen nach fehlenden Zutaten', () {
    final suggestions = CookSuggestions.of(
      [
        recipe(['200 g Nudeln', '2 Tomaten'], id: 'a', title: 'Pasta'),
        recipe(['200 g Nudeln', '100 ml Sahne'], id: 'b', title: 'Sahnenudeln'),
        recipe(
          ['200 g Nudeln', '1 Zucchini', '1 Paprika', '100 g Feta'],
          id: 'c',
          title: 'Gemüsepfanne',
        ),
        recipe(
          ['2 Tomaten', '1 Gurke', '1 Zwiebel', '100 g Feta', '50 g Oliven'],
          id: 'd',
          title: 'Bauernsalat',
        ),
        recipe(
          ['1 Kürbis', '1 Zwiebel', '500 ml Brühe', '100 ml Sahne'],
          id: 'e',
          title: 'Kürbissuppe',
        ),
      ],
      pantry,
      today: _today,
    );

    expect(suggestions.ready.map((m) => m.recipe.title), ['Pasta']);
    expect(suggestions.almost.map((m) => m.recipe.title), ['Sahnenudeln']);
    // Aufsteigend nach fehlenden Zutaten: 3 vor 4.
    expect(suggestions.more.map((m) => m.recipe.title), [
      'Gemüsepfanne',
      'Bauernsalat',
      'Kürbissuppe',
    ]);
    expect(suggestions.more.map((m) => m.missing), [3, 4, 4]);
    expect(suggestions.isEmpty, isFalse);
  });

  test('bei gleicher Anzahl fehlender Zutaten nach Titel sortiert', () {
    final suggestions = CookSuggestions.of(
      [
        recipe(['1 Kürbis', '1 Lauch', '1 Kohl'], id: 'z', title: 'Zuppa'),
        recipe(['1 Kürbis', '1 Lauch', '1 Kohl'], id: 'a', title: 'auflauf'),
      ],
      pantry,
      today: _today,
    );
    expect(suggestions.more.map((m) => m.recipe.title), ['auflauf', 'Zuppa']);
  });

  test('Rezepte ohne Zutaten oder mit unklaren Zutaten fehlen', () {
    final suggestions = CookSuggestions.of(
      [
        recipe([], id: 'leer', title: 'Leer'),
        // MHD überschritten: „bitte prüfen“.
        recipe(['250 g Quark'], id: 'unklar', title: 'Unklar'),
      ],
      [
        pantryItem(
          'Quark',
          500,
          'g',
          dateKind: DateKind.bestBefore,
          date: _today.subtract(const Duration(days: 3)),
        ),
      ],
      today: _today,
    );
    expect(suggestions.isEmpty, isTrue);
  });

  test('Metazeile nennt bei vielen fehlenden Zutaten nur die Anzahl', () {
    final suggestions = CookSuggestions.of(
      [
        recipe(['200 g Nudeln', '100 ml Sahne'], id: 'b', title: 'Sahne'),
        recipe(['1 Kürbis', '1 Lauch', '1 Kohl', '1 Zwiebel'], id: 'c'),
      ],
      pantry,
      today: _today,
    );
    expect(cookableMeta(suggestions.almost.single), 'Fehlt: Sahne');
    expect(cookableMeta(suggestions.more.single), '4 Zutaten fehlen');
  });
}
