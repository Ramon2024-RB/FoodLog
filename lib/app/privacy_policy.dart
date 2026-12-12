import 'legal_info.dart';

/// Abschnitt der Datenschutzerklärung.
class PrivacySection {
  const PrivacySection(this.title, this.paragraphs);

  final String title;
  final List<String> paragraphs;
}

/// Datenschutzerklärung von FoodLog. Derselbe Text liegt wortgleich in
/// AppStore/Datenschutzerklaerung.md.
abstract final class PrivacyPolicy {
  static const String title = 'Datenschutzerklärung FoodLog';

  static const String updated = 'Stand: Dezember 2026';

  static const List<PrivacySection> sections = [
    PrivacySection('Kurz gesagt', [
      'FoodLog erhebt keine personenbezogenen Daten. Alles, was du in '
          'der App einträgst, bleibt auf deinem Gerät. Es gibt kein '
          'Konto, keinen Server, keine Cloud, keine Werbung und kein '
          'Tracking.',
    ]),
    PrivacySection('Welche Daten die App speichert', [
      'Du kannst Rezepte (mit Zutaten, Zubereitungsschritten, Notizen '
          'und Fotos), deinen Vorrat, die Einkaufsliste und einen '
          'Essensplan erfassen. Diese Angaben speichert FoodLog '
          'ausschließlich lokal in einer Datenbank im geschützten '
          'Speicherbereich der App auf deinem Gerät.',
      'Der Anbieter von FoodLog hat keinen Zugriff auf diese Daten. '
          'Sie werden nicht an den Anbieter oder an Dritte übertragen.',
    ]),
    PrivacySection('Fotos und Kamera', [
      'Wenn du einem Rezept ein Foto hinzufügst, greift FoodLog nur '
          'in diesem Moment auf die Kamera oder auf das von dir '
          'ausgewählte Foto zu. Das Foto wird als Kopie im '
          'Speicherbereich der App abgelegt. Auf deine übrige '
          'Fotomediathek greift FoodLog nicht zu.',
      'Möchtest du ein Rezept aus Fotos oder Screenshots übernehmen oder '
          'Rezeptseiten aus einem Kochbuch mit der Kamera scannen, erkennt '
          'FoodLog den Text darauf ausschließlich auf deinem Gerät; '
          'Bilder, Scans und Text werden nicht übertragen. Die Kamera nutzt '
          'FoodLog dafür nur, solange du selbst scannst. Bilder und '
          'gescannte Seiten werden nur dafür kurz zwischengespeichert und '
          'danach gelöscht. Gespeichert wird nur '
          'das Rezept, das du nach der Prüfung sicherst, und ein Bild nur, '
          'wenn du es ausdrücklich als Rezeptfoto wählst.',
      'Englische Rezepte kannst du vor dem Speichern ins Deutsche '
          'übersetzen lassen. Die Übersetzung erfolgt mit der '
          'Übersetzungsfunktion von iOS ausschließlich auf deinem Gerät, der '
          'Rezepttext wird nicht übertragen; fehlt das Sprachpaket, bietet '
          'das System an, es von Apple zu laden.',
    ]),
    PrivacySection('Mikrofon und Spracherkennung', [
      'Die Spracheingabe in der Einkaufsliste nutzt das Mikrofon nur, '
          'solange du sie selbst startest. Die Sprache wird '
          'ausschließlich auf deinem Gerät in Text umgewandelt und nicht '
          'übertragen. Ist eine Erkennung auf dem Gerät nicht möglich, '
          'bietet FoodLog die Spracheingabe nicht an. Aufnahmen werden '
          'nicht gespeichert.',
      'Die Erlaubnis für Mikrofon und Spracherkennung fragt FoodLog erst, '
          'wenn du zum ersten Mal auf das Mikrofon tippst. Du kannst sie '
          'jederzeit in den Einstellungen deines Geräts widerrufen.',
    ]),
    PrivacySection('Siri-Kurzbefehle', [
      'Über den Kurzbefehl „Zur FoodLog-Einkaufsliste hinzufügen“ '
          'kannst du Artikel per Siri eintragen, ohne die App zu öffnen; '
          '„FoodLog-Einkaufsliste öffnen“ zeigt die Liste in der App. Die '
          'Spracheingabe verarbeitet dabei Siri als Teil des Betriebssystems '
          'nach den Datenschutzbestimmungen von Apple. FoodLog erhält nur '
          'den erkannten Text und speichert ihn als Artikel auf deiner '
          'Einkaufsliste auf deinem Gerät.',
    ]),
    PrivacySection('Mitteilungen', [
      'Für Kochtimer kann FoodLog lokale Mitteilungen anzeigen. Sie '
          'werden auf deinem Gerät geplant, es wird kein Server und kein '
          'Push-Dienst verwendet. Die Erlaubnis fragt FoodLog erst, wenn '
          'du zum ersten Mal einen Timer startest. Du kannst sie '
          'jederzeit in den Einstellungen deines Geräts widerrufen.',
    ]),
    PrivacySection('Keine Server, keine Cloud, kein Tracking', [
      'FoodLog baut keine Verbindung zu Servern des Anbieters auf und '
          'nutzt keine Cloud-Synchronisation. Die App enthält keine '
          'Werbung, keine Analyse- oder Tracking-Dienste und keine '
          'Drittanbieter-SDKs, die Daten übertragen.',
    ]),
    PrivacySection('Weitergabe durch dich', [
      'Daten verlassen das Gerät nur, wenn du sie selbst teilst oder '
          'exportierst, z. B. als Backup über das Teilen-Menü des '
          'Systems. Wohin die Datei geht (z. B. Dateien, Mail, '
          'Messenger), entscheidest du; dort gelten die '
          'Datenschutzbestimmungen des jeweiligen Dienstes.',
      'Backups enthalten alle Daten der App einschließlich Fotos und '
          'sind nicht verschlüsselt. Bewahre sie deshalb sorgfältig auf '
          'und teile sie nur mit Personen, denen du vertraust.',
    ]),
    PrivacySection('Löschen', [
      'Du kannst Rezepte, Vorrat, Einträge der Einkaufsliste und des '
          'Essensplans jederzeit in der App löschen. Wenn du die App '
          'löschst, werden alle in ihr gespeicherten Daten vom Gerät '
          'entfernt. Selbst erstellte Backups musst du gesondert löschen.',
    ]),
    PrivacySection('Deine Rechte', [
      'Nach der Datenschutz-Grundverordnung (DSGVO) hast du unter '
          'anderem das Recht auf Auskunft, Berichtigung, Löschung, '
          'Einschränkung der Verarbeitung, Datenübertragbarkeit und '
          'Widerspruch sowie das Recht auf Beschwerde bei einer '
          'Datenschutz-Aufsichtsbehörde.',
      'Da der Anbieter keine Daten von dir verarbeitet und keinen '
          'Zugriff auf die Daten in der App hat, kann er dazu keine Daten '
          'herausgeben oder löschen. Du selbst hast jederzeit vollen '
          'Zugriff: Du kannst alle Daten in der App einsehen, ändern, '
          'exportieren und löschen.',
    ]),
    PrivacySection('Kontakt', [LegalInfo.email]),
  ];
}
