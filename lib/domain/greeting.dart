/// Gruß nach Tageszeit für die Kopfkarte auf „Heute“.
library;

abstract final class Greeting {
  /// 05:00–10:59 „Guten Morgen“, 11:00–16:59 „Guten Tag“,
  /// 17:00–04:59 „Guten Abend“.
  static String forTime(DateTime time) {
    final hour = time.hour;
    if (hour >= 5 && hour < 11) return 'Guten Morgen';
    if (hour >= 11 && hour < 17) return 'Guten Tag';
    return 'Guten Abend';
  }
}
