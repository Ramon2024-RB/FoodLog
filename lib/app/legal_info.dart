/// Kontaktangaben der App. Bewusst nur die E-Mail-Adresse.
abstract final class LegalInfo {
  static const String email = 'support@ramorift.com';

  /// Betreff neuer Mails aus der App.
  static const String mailSubject = 'FoodLog';

  /// `mailto:`-Adresse mit URL-kodiertem Betreff. Öffnet nur die Mail-App
  /// des Geräts; FoodLog selbst sendet nichts.
  static Uri get mailUri => Uri(
    scheme: 'mailto',
    path: email,
    query: 'subject=${Uri.encodeComponent(mailSubject)}',
  );
}
