/// Haltbarkeit von Vorratsartikeln: Verbrauchsdatum, MHD oder keins.
///
/// Das Verbrauchsdatum gilt für leicht verderbliche Ware (z. B. Hackfleisch,
/// Fisch). Ist es überschritten, darf die Ware nicht mehr gegessen werden und
/// zählt im Abgleich nicht als vorhanden. Ein überschrittenes MHD ist nur ein
/// Hinweis: Die Ware ist oft noch gut und muss geprüft werden.
library;

import '../data/models/pantry_item.dart';

enum DateKind {
  useBy('Verbrauchsdatum', 'Verbrauch bis'),
  bestBefore('MHD', 'MHD'),
  none('Keins', 'Keins');

  const DateKind(this.label, this.shortLabel);

  final String label;

  /// Kurze Beschriftung für Auswahl-Segmente (angelehnt an „zu verbrauchen
  /// bis“), damit sie nie umbricht.
  final String shortLabel;

  /// Reihenfolge in der Auswahl: MHD als häufigster Fall zuerst.
  static const List<DateKind> choiceOrder = [bestBefore, useBy, none];

  static DateKind fromKey(String? key) => DateKind.values.firstWhere(
    (kind) => kind.name == key,
    orElse: () => DateKind.bestBefore,
  );
}

/// Zustand eines Artikels, vom dringendsten zum unkritischen.
enum ExpiryLevel {
  /// Verbrauchsdatum überschritten: nicht mehr verzehren.
  useByExpired,

  /// Verbrauchsdatum heute bis in [ShelfLife.useBySoonDays] Tagen.
  useBySoon,

  /// MHD überschritten: prüfen.
  bestBeforeExpired,

  /// MHD heute bis in [ShelfLife.bestBeforeSoonDays] Tagen.
  bestBeforeSoon,

  /// Datum liegt weiter in der Zukunft.
  ok,

  /// Kein Datum erfasst.
  none,
}

class ExpiryInfo {
  const ExpiryInfo(this.level, this.daysLeft);

  final ExpiryLevel level;

  /// Tage bis zum Datum (negativ = überschritten) oder `null` ohne Datum.
  final int? daysLeft;

  bool get isExpired =>
      level == ExpiryLevel.useByExpired ||
      level == ExpiryLevel.bestBeforeExpired;

  bool get isDueSoon =>
      level == ExpiryLevel.useBySoon || level == ExpiryLevel.bestBeforeSoon;
}

abstract final class ShelfLife {
  static const int useBySoonDays = 2;
  static const int bestBeforeSoonDays = 3;

  static DateTime dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  /// Ganze Kalendertage von [from] bis [to] (unabhängig von Sommerzeit).
  static int daysBetween(DateTime from, DateTime to) => DateTime.utc(
    to.year,
    to.month,
    to.day,
  ).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

  static ExpiryInfo evaluate(DateKind kind, DateTime? date, DateTime today) {
    if (kind == DateKind.none || date == null) {
      return const ExpiryInfo(ExpiryLevel.none, null);
    }
    final days = daysBetween(today, date);
    if (kind == DateKind.useBy) {
      if (days < 0) return ExpiryInfo(ExpiryLevel.useByExpired, days);
      if (days <= useBySoonDays) return ExpiryInfo(ExpiryLevel.useBySoon, days);
      return ExpiryInfo(ExpiryLevel.ok, days);
    }
    if (days < 0) return ExpiryInfo(ExpiryLevel.bestBeforeExpired, days);
    if (days <= bestBeforeSoonDays) {
      return ExpiryInfo(ExpiryLevel.bestBeforeSoon, days);
    }
    return ExpiryInfo(ExpiryLevel.ok, days);
  }

  static ExpiryInfo of(PantryItem item, DateTime today) =>
      evaluate(item.dateKind, item.expiryDate, today);

  /// `true`, wenn das Verbrauchsdatum überschritten ist. Solche Ware zählt
  /// im Abgleich und beim Vorratsabzug nicht als vorhanden.
  static bool isUnsafe(PantryItem item, DateTime today) =>
      of(item, today).level == ExpiryLevel.useByExpired;

  /// Anzahl für „läuft bald ab“ – ohne bereits Abgelaufenes.
  static int dueSoonCount(Iterable<PantryItem> items, DateTime today) =>
      items.where((item) => of(item, today).isDueSoon).length;

  /// Anzahl abgelaufener Artikel (Verbrauchsdatum oder MHD überschritten).
  static int expiredCount(Iterable<PantryItem> items, DateTime today) =>
      items.where((item) => of(item, today).isExpired).length;

  /// Artikel, die bald ablaufen oder abgelaufen sind: Abgelaufenes zuerst
  /// (Verbrauchsdatum vor MHD), danach nach Datum. Leere Grundvorrat-Einträge
  /// werden nicht angezeigt.
  static List<PantryItem> expiringSoon(
    Iterable<PantryItem> items,
    DateTime today, {
    int? limit,
  }) {
    final relevant = items.where((item) {
      if (item.quantity <= 0) return false;
      final info = of(item, today);
      return info.isExpired || info.isDueSoon;
    }).toList();
    relevant.sort((a, b) {
      final first = of(a, today);
      final second = of(b, today);
      final byExpired = (first.isExpired ? 0 : 1).compareTo(
        second.isExpired ? 0 : 1,
      );
      if (byExpired != 0) return byExpired;
      final byLevel = first.level.index.compareTo(second.level.index);
      if (first.isExpired && byLevel != 0) return byLevel;
      final byDays = first.daysLeft!.compareTo(second.daysLeft!);
      if (byDays != 0) return byDays;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return limit == null ? relevant : relevant.take(limit).toList();
  }

  /// Reihenfolge für den Verbrauch: zuerst ablaufende Ware, Artikel ohne
  /// Datum zuletzt, bei Gleichstand der ältere Eintrag zuerst.
  static int consumeOrder(PantryItem a, PantryItem b) {
    final first = a.dateKind == DateKind.none ? null : a.expiryDate;
    final second = b.dateKind == DateKind.none ? null : b.expiryDate;
    if (first != null && second != null) {
      final byDate = first.compareTo(second);
      if (byDate != 0) return byDate;
    } else if (first != null) {
      return -1;
    } else if (second != null) {
      return 1;
    }
    return a.createdAt.compareTo(b.createdAt);
  }
}
