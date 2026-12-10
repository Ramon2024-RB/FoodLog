# FoodLog

FoodLog ist eine iPhone-App für die eigene Küche: Rezepte sammeln, den Vorrat
im Blick behalten und die Einkaufsliste führen. Alle Daten bleiben
ausschließlich auf dem Gerät – ohne Konto, ohne Cloud, ohne Tracking.

## Funktionen

- **Rezepte** mit Zutaten, Zubereitungsschritten, Titel- und Schrittfotos,
  Ordnern (auch verschachtelt), Favoriten, Suche und Filtern.
- **Portionen umrechnen**: Mengen werden küchentauglich gerundet
  (z. B. 1500 g → 1,5 kg, Stück auf halbe Einheiten). Prise, Messerspitze und
  „nach Geschmack" bleiben unverändert.
- **Vorrat** mit Menge, Einheit, Kategorie, Lagerort und Mindesthaltbarkeits-
  datum; Verbrauch in Schritten oder frei, aufgebrauchte Lebensmittel direkt
  auf die Einkaufsliste.
- **Einkaufsliste**: gleiche Artikel mit gleicher Einheit werden
  zusammengeführt.
- **Was kann ich kochen?** – Abgleich der Rezepte mit dem Vorrat inklusive
  Einheitenumrechnung (g/kg, ml/l, EL/TL); fehlende Zutaten lassen sich auf die
  Einkaufsliste übernehmen.

## Technik

- Flutter (Dart 3), Zielplattform iPhone ab iOS 15, Sprache Deutsch
- Oberfläche mit `package:material_ui`; deutsche Lokalisierung über
  `GlobalMaterialLocalizations`
- Lokale SQLite-Datenbank (`package:sqlite3`) in `Documents/foodlog.db`
- Fotos im App-Ordner `Documents/recipe_photos/`, in der Datenbank nur als
  relativer Pfad gespeichert

## Projektstruktur

```
lib/
  app/            App, Tab-Leiste, Theme
  data/           Datenbank, Schema-Migrationen, Speicherklassen, Fotodateien
    models/       Datenklassen (Rezept, Vorrat, Einkauf)
  domain/         Fachlogik ohne Oberfläche: Einheiten, Mengen-Parser,
                  Skalierung und Rundung, Vorratsabgleich
  features/       Bildschirme (Start, Rezepte, Vorrat, Einkauf, Kochen, Plan)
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
