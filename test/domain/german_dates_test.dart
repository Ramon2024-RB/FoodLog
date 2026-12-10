import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/domain/german_dates.dart';

void main() {
  test('Wochenbeginn ist Montag', () {
    expect(
      GermanDates.weekStart(DateTime(2026, 12, 10, 18)),
      DateTime(2026, 12, 7),
    );
    expect(
      GermanDates.weekStart(DateTime(2026, 12, 13)),
      DateTime(2026, 12, 7),
    );
    expect(GermanDates.weekStart(DateTime(2026, 12, 7)), DateTime(2026, 12, 7));
  });

  test('Kalenderwoche nach ISO 8601', () {
    expect(GermanDates.isoWeek(DateTime(2026, 12, 7)), 50);
    expect(GermanDates.isoWeek(DateTime(2026, 12, 28)), 53);
    expect(GermanDates.isoWeek(DateTime(2027, 1, 4)), 1);
  });

  test('Beschriftungen', () {
    expect(GermanDates.weekLabel(DateTime(2026, 12, 7)), 'KW 50 · 7.–13. Dez.');
    expect(
      GermanDates.weekLabel(DateTime(2026, 12, 28)),
      'KW 53 · 28. Dez.–3. Jan.',
    );
    expect(GermanDates.longDay(DateTime(2026, 12, 7)), 'Montag, 7. Dez.');
    expect(GermanDates.shortDay(DateTime(2026, 3, 1)), 'So., 1. März');
    expect(GermanDates.numeric(DateTime(2027, 1, 12)), '12.01.');
  });

  test('Wochentage über den Monatswechsel', () {
    final days = GermanDates.weekDays(DateTime(2026, 12, 28));
    expect(days.last, DateTime(2027, 1, 3));
    expect(days, hasLength(7));
  });
}
