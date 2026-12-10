/// Datumsangaben auf Deutsch für Essensplan und Vorrat
/// („Montag, 8. Dez.“, „KW 50 · 8.–14. Dez.“).
library;

import 'shelf_life.dart';

abstract final class GermanDates {
  static const List<String> weekdays = [
    'Montag',
    'Dienstag',
    'Mittwoch',
    'Donnerstag',
    'Freitag',
    'Samstag',
    'Sonntag',
  ];

  static const List<String> weekdaysShort = [
    'Mo.',
    'Di.',
    'Mi.',
    'Do.',
    'Fr.',
    'Sa.',
    'So.',
  ];

  static const List<String> monthsShort = [
    'Jan.',
    'Feb.',
    'März',
    'Apr.',
    'Mai',
    'Juni',
    'Juli',
    'Aug.',
    'Sept.',
    'Okt.',
    'Nov.',
    'Dez.',
  ];

  static const List<String> months = [
    'Januar',
    'Februar',
    'März',
    'April',
    'Mai',
    'Juni',
    'Juli',
    'August',
    'September',
    'Oktober',
    'November',
    'Dezember',
  ];

  /// Montag der Woche, in der [date] liegt.
  static DateTime weekStart(DateTime date) {
    final day = ShelfLife.dateOnly(date);
    return DateTime(day.year, day.month, day.day - (day.weekday - 1));
  }

  /// Die sieben Tage Mo–So ab [monday].
  static List<DateTime> weekDays(DateTime monday) => [
    for (var i = 0; i < 7; i++)
      DateTime(monday.year, monday.month, monday.day + i),
  ];

  /// Kalenderwoche nach ISO 8601.
  static int isoWeek(DateTime date) {
    final day = DateTime.utc(date.year, date.month, date.day);
    final thursday = day.add(Duration(days: 4 - day.weekday));
    final firstOfYear = DateTime.utc(thursday.year, 1, 1);
    return thursday.difference(firstOfYear).inDays ~/ 7 + 1;
  }

  /// „8. Dez.“
  static String dayMonth(DateTime date) =>
      '${date.day}. ${monthsShort[date.month - 1]}';

  /// „Montag, 8. Dez.“
  static String longDay(DateTime date) =>
      '${weekdays[date.weekday - 1]}, ${dayMonth(date)}';

  /// „Mittwoch, 10. Dezember“
  static String fullDay(DateTime date) =>
      '${weekdays[date.weekday - 1]}, ${date.day}. ${months[date.month - 1]}';

  /// „10.12.2026“
  static String numericWithYear(DateTime date) =>
      '${numeric(date)}${date.year}';

  /// „Mo., 8. Dez.“
  static String shortDay(DateTime date) =>
      '${weekdaysShort[date.weekday - 1]}, ${dayMonth(date)}';

  /// „12.01.“
  static String numeric(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}.'
      '${date.month.toString().padLeft(2, '0')}.';

  /// „KW 50 · 8.–14. Dez.“ bzw. „KW 1 · 29. Dez.–4. Jan.“
  static String weekLabel(DateTime monday) {
    final sunday = DateTime(monday.year, monday.month, monday.day + 6);
    final range = monday.month == sunday.month
        ? '${monday.day}.–${dayMonth(sunday)}'
        : '${dayMonth(monday)}–${dayMonth(sunday)}';
    return 'KW ${isoWeek(monday)} · $range';
  }
}
