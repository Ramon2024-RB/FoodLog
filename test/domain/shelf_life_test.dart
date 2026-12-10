import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/domain/shelf_life.dart';

import '../support/fixtures.dart';

final _today = DateTime(2026, 12, 10);

void main() {
  group('evaluate', () {
    ExpiryLevel level(DateKind kind, DateTime? date) =>
        ShelfLife.evaluate(kind, date, _today).level;

    test('Verbrauchsdatum', () {
      expect(
        level(DateKind.useBy, DateTime(2026, 12, 9)),
        ExpiryLevel.useByExpired,
      );
      expect(
        level(DateKind.useBy, DateTime(2026, 12, 10)),
        ExpiryLevel.useBySoon,
      );
      expect(
        level(DateKind.useBy, DateTime(2026, 12, 12)),
        ExpiryLevel.useBySoon,
      );
      expect(level(DateKind.useBy, DateTime(2026, 12, 13)), ExpiryLevel.ok);
    });

    test('MHD', () {
      expect(
        level(DateKind.bestBefore, DateTime(2026, 12, 1)),
        ExpiryLevel.bestBeforeExpired,
      );
      expect(
        level(DateKind.bestBefore, DateTime(2026, 12, 13)),
        ExpiryLevel.bestBeforeSoon,
      );
      expect(
        level(DateKind.bestBefore, DateTime(2026, 12, 14)),
        ExpiryLevel.ok,
      );
    });

    test('ohne Datum oder Datumsart „Keins“', () {
      expect(level(DateKind.none, DateTime(2026, 1, 1)), ExpiryLevel.none);
      expect(level(DateKind.bestBefore, null), ExpiryLevel.none);
    });

    test('Tage zählen über die Zeitumstellung korrekt', () {
      expect(
        ShelfLife.daysBetween(DateTime(2026, 3, 28), DateTime(2026, 3, 30)),
        2,
      );
    });
  });

  test('Verbrauchsdatum überschritten ist unsicher, MHD nicht', () {
    final meat = pantryItem(
      'Hackfleisch',
      500,
      'g',
      dateKind: DateKind.useBy,
      date: DateTime(2026, 12, 9),
    );
    final yoghurt = pantryItem(
      'Joghurt',
      1,
      'Becher',
      dateKind: DateKind.bestBefore,
      date: DateTime(2026, 12, 1),
    );
    expect(ShelfLife.isUnsafe(meat, _today), isTrue);
    expect(ShelfLife.isUnsafe(yoghurt, _today), isFalse);
  });

  test('„läuft bald ab“ zählt Abgelaufenes nicht mit', () {
    final items = [
      pantryItem(
        'A',
        1,
        'g',
        dateKind: DateKind.useBy,
        date: DateTime(2026, 12, 8),
      ),
      pantryItem(
        'B',
        1,
        'g',
        dateKind: DateKind.bestBefore,
        date: DateTime(2026, 12, 1),
      ),
      pantryItem(
        'C',
        1,
        'g',
        dateKind: DateKind.useBy,
        date: DateTime(2026, 12, 11),
      ),
      pantryItem(
        'D',
        1,
        'g',
        dateKind: DateKind.bestBefore,
        date: DateTime(2026, 12, 12),
      ),
      pantryItem(
        'E',
        1,
        'g',
        dateKind: DateKind.bestBefore,
        date: DateTime(2027, 1, 1),
      ),
      pantryItem('F', 1, 'g'),
    ];
    expect(ShelfLife.dueSoonCount(items, _today), 2);
    expect(ShelfLife.expiredCount(items, _today), 2);
  });

  test('expiringSoon: Abgelaufenes zuerst, Verbrauchsdatum vor MHD', () {
    final items = [
      pantryItem(
        'MHD bald',
        1,
        'g',
        dateKind: DateKind.bestBefore,
        date: DateTime(2026, 12, 11),
      ),
      pantryItem(
        'MHD alt',
        1,
        'g',
        dateKind: DateKind.bestBefore,
        date: DateTime(2026, 11, 1),
      ),
      pantryItem(
        'Verbr. alt',
        1,
        'g',
        dateKind: DateKind.useBy,
        date: DateTime(2026, 12, 9),
      ),
      pantryItem(
        'Verbr. heute',
        1,
        'g',
        dateKind: DateKind.useBy,
        date: DateTime(2026, 12, 10),
      ),
      pantryItem(
        'leer',
        0,
        'g',
        dateKind: DateKind.useBy,
        date: DateTime(2026, 12, 9),
        staple: true,
      ),
      pantryItem(
        'später',
        1,
        'g',
        dateKind: DateKind.bestBefore,
        date: DateTime(2027, 1, 1),
      ),
    ];
    final names = ShelfLife.expiringSoon(items, _today).map((i) => i.name);
    expect(names, ['Verbr. alt', 'MHD alt', 'Verbr. heute', 'MHD bald']);
    expect(ShelfLife.expiringSoon(items, _today, limit: 2), hasLength(2));
  });

  test('Verbrauchsreihenfolge: zuerst ablaufende Ware, ohne Datum zuletzt', () {
    final items = [
      pantryItem('ohne', 1, 'g', id: 'a'),
      pantryItem(
        'spät',
        1,
        'g',
        id: 'b',
        dateKind: DateKind.bestBefore,
        date: DateTime(2027, 1, 1),
      ),
      pantryItem(
        'früh',
        1,
        'g',
        id: 'c',
        dateKind: DateKind.useBy,
        date: DateTime(2026, 12, 11),
      ),
    ]..sort(ShelfLife.consumeOrder);
    expect(items.map((i) => i.name), ['früh', 'spät', 'ohne']);
  });
}
