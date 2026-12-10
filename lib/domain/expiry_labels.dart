/// Texte für Haltbarkeits-Badges im Vorrat und auf „Heute“.
///
/// Die Kurzform „Verbr.“ bzw. „MHD“ steht immer im Text, damit der
/// Unterschied zwischen strengem Verbrauchsdatum und mildem MHD auch ohne
/// Farbe erkennbar ist.
library;

import '../data/models/pantry_item.dart';
import 'german_dates.dart';
import 'shelf_life.dart';

/// Gestaltung des Badges.
enum BadgeTone {
  /// Gefüllt in Fehlerfarbe (Verbrauchsdatum überschritten).
  danger,

  /// Fehlerfarbe auf heller Fläche (Verbrauchsdatum bald).
  error,

  /// Warnfarbe auf heller Fläche (MHD).
  warning,

  /// Nebentext ohne Fläche.
  neutral,
}

class ExpiryLabel {
  const ExpiryLabel({
    required this.text,
    required this.spoken,
    required this.tone,
    this.hint,
  });

  /// Kurztext im Badge, z. B. „MHD Fr.“.
  final String text;

  /// Ausführliche Beschreibung für VoiceOver.
  final String spoken;
  final BadgeTone tone;

  /// Zusätzlicher Untertitel, z. B. „Oft noch gut – prüfen“.
  final String? hint;
}

abstract final class ExpiryLabels {
  /// Badge für [item] oder `null`, wenn kein Datum erfasst ist.
  static ExpiryLabel? of(PantryItem item, DateTime today) {
    final info = ShelfLife.of(item, today);
    final date = item.expiryDate;
    if (date == null) return null;
    final days = info.daysLeft ?? 0;
    final weekday = GermanDates.weekdaysShort[date.weekday - 1];
    final longDate = GermanDates.longDay(date);
    switch (info.level) {
      case ExpiryLevel.useByExpired:
        return const ExpiryLabel(
          text: 'Nicht mehr verzehren',
          spoken: 'Verbrauchsdatum überschritten, nicht mehr verzehren',
          tone: BadgeTone.danger,
        );
      case ExpiryLevel.useBySoon:
        return ExpiryLabel(
          text: switch (days) {
            0 => 'Heute verbrauchen',
            1 => 'Morgen verbrauchen',
            _ => 'Verbr. bis $weekday',
          },
          spoken: switch (days) {
            0 => 'Verbrauchsdatum heute, heute verbrauchen',
            1 => 'Verbrauchsdatum morgen',
            _ => 'Verbrauchsdatum $longDate',
          },
          tone: BadgeTone.error,
        );
      case ExpiryLevel.bestBeforeExpired:
        return const ExpiryLabel(
          text: 'MHD abgelaufen',
          spoken: 'Mindesthaltbarkeitsdatum abgelaufen, oft noch gut, prüfen',
          tone: BadgeTone.warning,
          hint: 'Oft noch gut – prüfen',
        );
      case ExpiryLevel.bestBeforeSoon:
        return ExpiryLabel(
          text: switch (days) {
            0 => 'MHD heute',
            1 => 'MHD morgen',
            _ => 'MHD $weekday',
          },
          spoken: switch (days) {
            0 => 'Mindesthaltbarkeitsdatum heute',
            1 => 'Mindesthaltbarkeitsdatum morgen',
            _ => 'Mindesthaltbarkeitsdatum $longDate',
          },
          tone: BadgeTone.warning,
        );
      case ExpiryLevel.ok:
        final isUseBy = item.dateKind == DateKind.useBy;
        return ExpiryLabel(
          text: '${isUseBy ? 'Verbr.' : 'MHD'} ${GermanDates.numeric(date)}',
          spoken:
              '${isUseBy ? 'Verbrauchsdatum' : 'Mindesthaltbarkeitsdatum'} '
              '$longDate',
          tone: BadgeTone.neutral,
        );
      case ExpiryLevel.none:
        return null;
    }
  }
}
