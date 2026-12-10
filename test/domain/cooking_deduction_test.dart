import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/domain/cooking_deduction.dart';
import 'package:foodlog/domain/shelf_life.dart';

import '../support/fixtures.dart';

final _today = DateTime(2026, 12, 10);

void main() {
  test('zieht in Vorratseinheit ab und rechnet Portionen um', () {
    final plan = CookingDeduction.plan(
      recipe(['250 g Mehl', '2 Eier', '1/4 l Milch'], yieldCount: 4),
      2,
      [
        pantryItem('Mehl', 1, 'kg'),
        pantryItem('Eier', 6, 'Stück'),
        pantryItem('Milch', 1, 'l'),
      ],
      today: _today,
    );
    final byName = {for (final line in plan.lines) line.item.name: line};
    expect(byName['Mehl']!.amount, 0.125);
    expect(byName['Mehl']!.amountText, '125 g');
    expect(byName['Mehl']!.remainingText, '875 g');
    expect(byName['Eier']!.amount, 1);
    expect(byName['Milch']!.amount, 0.125);
    expect(plan.skipped, isEmpty);
  });

  test('zuerst ablaufende Ware, abgelaufenes Verbrauchsdatum nie', () {
    final plan = CookingDeduction.plan(recipe(['600 g Hackfleisch']), 2, [
      pantryItem(
        'Hack alt',
        500,
        'g',
        id: 'alt',
        dateKind: DateKind.useBy,
        date: DateTime(2026, 12, 9),
      ),
      pantryItem(
        'Rinderhack',
        400,
        'g',
        id: 'spät',
        dateKind: DateKind.useBy,
        date: DateTime(2026, 12, 14),
      ),
      pantryItem(
        'Hackfleisch',
        400,
        'g',
        id: 'früh',
        dateKind: DateKind.useBy,
        date: DateTime(2026, 12, 11),
      ),
    ], today: _today);
    final amounts = {for (final l in plan.lines) l.item.id: l.amount};
    expect(amounts, {'früh': 400, 'spät': 200});
    final early = plan.lines.firstWhere((l) => l.item.id == 'früh');
    expect(early.usesUp, isTrue);
  });

  test('Umrechnung Stück → g und EL → g', () {
    final plan = CookingDeduction.plan(
      recipe(['2 Zwiebeln', '2 EL Zucker']),
      2,
      [pantryItem('Zwiebeln', 1, 'kg'), pantryItem('Zucker', 500, 'g')],
      today: _today,
    );
    final amounts = {for (final l in plan.lines) l.item.name: l.amount};
    expect(amounts['Zwiebeln'], 0.16);
    expect(amounts['Zucker'], 30);
  });

  test('gleicher Artikel aus mehreren Zeilen wird zusammengefasst', () {
    final plan = CookingDeduction.plan(
      recipe(['## Teig', '200 g Mehl', '## Streusel', '100 g Mehl']),
      2,
      [pantryItem('Mehl', 1000, 'g')],
      today: _today,
    );
    expect(plan.lines.single.amount, 300);
    expect(plan.lines.single.ingredients, hasLength(2));
  });

  test('nicht abziehbare Zutaten mit Grund', () {
    final plan = CookingDeduction.plan(
      recipe([
        '200 g Feta',
        'Salz nach Geschmack',
        '500 ml Wasser',
        'Petersilie',
        '2 Zehen Knoblauch',
      ]),
      2,
      [
        pantryItem('Salz', 500, 'g', staple: true),
        pantryItem('Petersilie', 1, 'Bund'),
        pantryItem('Knoblauch', 1, 'Stück'),
      ],
      today: _today,
    );
    expect(plan.lines, isEmpty);
    expect(
      {for (final s in plan.skipped) s.text: s.reason},
      {
        '200 g Feta': SkipReason.notInPantry,
        'Salz nach Geschmack': SkipReason.negligible,
        '500 ml Wasser': SkipReason.alwaysAvailable,
        'Petersilie': SkipReason.noAmount,
        '2 Zehen Knoblauch': SkipReason.unitMismatch,
      },
    );
  });

  test('Grundvorrat, der auf 0 fällt, kommt auf die Einkaufsliste', () {
    final plan = CookingDeduction.plan(recipe(['100 ml Öl']), 2, [
      pantryItem('Olivenöl', 100, 'ml', staple: true),
    ], today: _today);
    expect(plan.lines.single.staplesToShopping, isTrue);
  });
}
