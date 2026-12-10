# FoodLog

FoodLog ist eine iPhone-App für die eigene Küche: Rezepte sammeln, den Vorrat
im Blick behalten und die Einkaufsliste führen. Alle Daten bleiben
ausschließlich auf dem Gerät – ohne Konto, ohne Cloud, ohne Tracking.

## Funktionen

- **Heute**: Erste Schritte, heute geplante Mahlzeiten mit Kochmodus und
  „Gekocht“, bald ablaufender Vorrat, Kochvorschläge und offene Einkäufe.
- **Rezepte** mit Zutaten (auch mit Zwischenüberschriften), Zubereitungs-
  schritten, Titel- und Schrittfotos, Ordnern (auch verschachtelt), Favoriten
  und Suche. „Ergibt“ in Portionen, Stück oder Kuchen; Mengen werden
  küchentauglich umgerechnet. Die Detailseite zeigt je Zutat, ob sie vorrätig
  ist, und setzt Fehlendes nach einer Vorschau auf die Einkaufsliste.
- **Kochmodus** im Vollbild: ein Schritt pro Seite, Bildschirm bleibt an,
  Zutaten in der gewählten Menge, Timer aus Zeitangaben im Text (mehrere
  parallel, mit lokaler Mitteilung bei Ablauf), am Ende „Fertig gekocht“ mit
  Vorschau des Vorratsabzugs.
- **Essensplan** für Mittag und Abend der Woche; Einträge verschieben,
  tauschen, abhaken und die Zutaten der Woche auf die Einkaufsliste setzen.
- **Vorrat** mit Verbrauchsdatum oder MHD, Abteilung, Lagerort und Grundvorrat
  („Immer im Haus“). Aufgebrauchter Grundvorrat kommt automatisch auf die
  Einkaufsliste.
- **Einkaufsliste** nach Abteilungen, Eingabe wie „2 l Milch“, abgehakte
  Artikel lassen sich in den Vorrat übernehmen.
- **Wischen zum Löschen** mit „Rückgängig“ in allen Listen.
- **Backup**: alle Daten inklusive Fotos und Einstellungen als `.foodlog`-Datei
  über das Teilen-Menü oder „Speichern unter …“. Beim Wiederherstellen wird
  vorher eine Sicherheitskopie angelegt (die letzten drei bleiben erhalten).
- **Darstellung** System, Hell oder Dunkel; Schrift Nunito (SIL Open Font
  License).

## Technik

- Flutter (Dart 3), Zielplattform iPhone ab iOS 15, Sprache Deutsch
- Gestaltung nach `Design/Designvorgaben.md` (Farben als `FoodLogColors`,
  gemeinsame Bausteine in `lib/widgets/`)
- Oberfläche mit `package:material_ui`; deutsche Lokalisierung über
  `GlobalMaterialLocalizations`
- Lokale SQLite-Datenbank (`package:sqlite3`) in `Documents/foodlog.db`
- Fotos im App-Ordner `Documents/recipe_photos/`, in der Datenbank nur als
  relativer Pfad gespeichert
- Einstellungen in `Documents/foodlog_settings.json`, Sicherheitskopien vor dem
  Wiederherstellen in `Documents/safety_copies/`
- Lokale Mitteilungen für Kochtimer (`flutter_local_notifications`); die
  Erlaubnis wird erst beim ersten Timer erfragt

## Projektstruktur

```
lib/
  app/            App, Tab-Leiste, Theme, Datenschutzerklärung
  data/           Datenbank, Schema-Migrationen, Speicherklassen, Fotodateien
    models/       Datenklassen (Rezept, Vorrat, Einkauf)
  domain/         Fachlogik ohne Oberfläche: Einheiten, Mengen-Parser,
                  Skalierung und Rundung, Vorratsabgleich
  features/       Bildschirme (Heute, Rezepte, Vorrat, Einkauf, Mehr,
                  Kochmodus, Essensplan, Backup, Einstellungen)
  widgets/        Gemeinsame Bausteine (Gruppen, Sheets, Tab-Leiste, …)
test/             Unit- und Widget-Tests
ios/              Xcode-Projekt inkl. Datenschutz-Manifest (PrivacyInfo.xcprivacy)
```

## Datenbank und Migrationen

Die Schemaversion steht in `PRAGMA user_version`. Migrationen liegen in
`lib/data/schema.dart` und laufen beim Öffnen jeweils in einer eigenen
Transaktion:

1. Alle Tabellen in einer Datei anlegen und die Daten der Versionen bis 0.9
   (`foodlog_recipes.db`, `foodlog_pantry.db`) übernehmen. Die alten Dateien
   bleiben danach mit der Endung `.backup` liegen.
2. Absolute Fotopfade auf `recipe_photos/<datei>` kürzen.
3. Haltbarkeit (Verbrauchsdatum/MHD), Grundvorrat und Nachkaufmenge,
   Abteilungen, „Ergibt“ mit Einheit, Zwischenüberschriften in Zutaten und
   der Essensplan.

Ein Backup enthält die Schemaversion. Backups aus einer neueren App-Version
werden abgelehnt; ältere werden nach dem Wiederherstellen beim Öffnen
automatisch migriert.

Neue Schemaänderungen werden ausschließlich als weitere Migration angehängt.

## Entwicklung

```sh
flutter pub get
flutter analyze
flutter test
```

Die Tests laufen auch unter Linux. Die SQLite-Bibliothek liefert
`package:sqlite3` über seinen Build-Hook selbst mit (beim ersten Build wird sie
heruntergeladen).

Build für das iPhone (macOS mit Xcode):

```sh
flutter build ipa
```
