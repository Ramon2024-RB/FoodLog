# FoodLog

FoodLog ist eine iPhone-App für die eigene Küche: Rezepte sammeln, den Vorrat
im Blick behalten und die Einkaufsliste führen. Alle Daten bleiben
ausschließlich auf dem Gerät – ohne Konto, ohne Cloud, ohne Tracking.

## Funktionen

- **Heute**: Gruß nach Tageszeit und oben genau eine Kopfkarte – zum Start
  die Willkommenskarte mit drei ersten Schritten, danach „Was kochen wir
  heute?“ mit der nächsten Mahlzeit (planen, Kochmodus starten oder als
  gekocht markieren). Darunter heute geplante Mahlzeiten, bald ablaufender
  Vorrat, Kochvorschläge und offene Einkäufe.
- **Rezepte** mit Zutaten (auch mit Zwischenüberschriften), Zubereitungs-
  schritten, Titel- und Schrittfotos, Ordnern (auch verschachtelt), Favoriten
  und Suche. „Ergibt“ in Portionen, Stück, Kuchen, Broten oder Blechen; Mengen werden
  küchentauglich umgerechnet. Die Detailseite zeigt je Zutat, ob sie vorrätig
  ist, und setzt Fehlendes nach einer Vorschau auf die Einkaufsliste.
- **Rezept übernehmen** per Kamera-Scan von Kochbuchseiten (Apples
  Dokumentenscanner mit Zuschnitt, bis zu 6 Seiten), aus Foto oder Screenshot
  (bis zu 4 Bilder, z. B. ein Rezept über zwei Screenshots) oder aus
  eingefügtem Text. Jeder Weg zu einem neuen Rezept (Rezepte, Ordnerseiten,
  leerer Zustand, Heute) öffnet dieselbe Auswahl „Rezept hinzufügen“; aus
  einem Ordner angelegte Rezepte landen in diesem Ordner. Der Text wird
  ausschließlich auf dem Gerät erkannt (Apple Vision); FoodLog ordnet Titel,
  Zutaten (mit Zwischenüberschriften), Schritte, „Ergibt“ und Zeit zu und
  öffnet den Rezept-Editor zur Prüfung. Unsichere Zeilen stehen unter „Nicht
  zugeordnet“. Bilder und Scans werden danach gelöscht; kein Import über
  Links.
  Englischsprachige Rezepte (z. B. US- oder britische Kochbücher) werden
  erkannt; Mengen wie cups, oz, lb oder sticks rechnet FoodLog in g und ml um,
  °F und Gasstufen in °C (in der Prüfansicht abschaltbar). Deutsche Rezepte
  bleiben unverändert. Ein englisches Rezept lässt sich in der
  Prüfansicht ins Deutsche übersetzen (Apples Translation-Framework, nur auf
  dem Gerät; Mengen bleiben, übersetzt werden Titel, Zutatennamen,
  Zwischenüberschriften, Schritte, Notizen und nicht zugeordnete Zeilen;
  „Original anzeigen“ führt zurück).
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
  Artikel lassen sich per Button direkt in den Vorrat übernehmen (mit
  „Rückgängig“).
- **Spracheingabe** in der Einkaufsliste: „Milch, 2 Eier und Tomaten“ wird in
  einzelne Artikel zerlegt und vor dem Übernehmen zur Auswahl gezeigt. Die
  Sprache wird ausschließlich auf dem Gerät erkannt.
- **Siri-Kurzbefehle**: „Zur FoodLog-Einkaufsliste hinzufügen“ (auch
  „FoodLog-Einkaufsliste ergänzen“) trägt Artikel ein, ohne die App zu öffnen;
  „FoodLog-Einkaufsliste öffnen“ springt zum Einkauf.
- **Wischen zum Löschen** mit „Rückgängig“ in allen Listen.
- **Backup**: alle Daten inklusive Fotos und Einstellungen als `.foodlog`-Datei
  über das Teilen-Menü oder „Speichern unter …“. Beim Wiederherstellen wird
  vorher eine Sicherheitskopie angelegt (die letzten drei bleiben erhalten).
- **Darstellung** System, Hell oder Dunkel; Schrift Nunito (SIL Open Font
  License).

## Technik

- Flutter (Dart 3), Zielplattform iPhone ab iOS 18, Sprache Deutsch
- Gestaltung nach `Design/Designvorgaben.md` (Farben als `FoodLogColors`,
  gemeinsame Bausteine in `lib/widgets/`)
- Oberfläche mit `package:material_ui`; deutsche Lokalisierung über
  `GlobalMaterialLocalizations`
- Lokale SQLite-Datenbank (`package:sqlite3`) in `Documents/foodlog.db`;
  unter iOS über die SQLite des Systems (`hooks` in `pubspec.yaml`), weil der
  Siri-Kurzbefehl über dieselbe Bibliothek schreibt
- Fotos im App-Ordner `Documents/recipe_photos/`, in der Datenbank nur als
  relativer Pfad gespeichert
- Einstellungen in `Documents/foodlog_settings.json`, Sicherheitskopien vor dem
  Wiederherstellen in `Documents/safety_copies/`
- Lokale Mitteilungen für Kochtimer (`flutter_local_notifications`); die
  Erlaubnis wird erst beim ersten Timer erfragt

## Siri und Spracheingabe (iOS)

Der native Teil liegt in `ios/Runner/`:

- `ShoppingListIntents.swift`: App Intents „Zur Einkaufsliste hinzufügen“
  (läuft ohne die App zu öffnen) und „Einkaufsliste öffnen“ sowie die
  deutschen Siri-Sätze (`AppShortcutsProvider`). App Shortcuts brauchen
  weder ein Siri-Entitlement noch `NSSiriUsageDescription`.
- `ShoppingText.swift`: Nachbau der Dart-Logik zum Aufteilen, Mengen,
  Einheiten, Vergleichsschlüsseln und Abteilungen. Die Beispiele in
  `test/domain/shopping_input_test.dart` und
  `ios/RunnerTests/RunnerTests.swift` sind identisch – Änderungen immer auf
  beiden Seiten.
- `ShoppingListWriter.swift`: schreibt in `foodlog.db` (nur bei
  Schemaversion 3, sonst „Öffne FoodLog einmal, dann klappt es.“) und
  führt gleiche offene Artikel wie die App zusammen.
- `ShortcutBridge.swift`: Kanal `foodlog/shortcuts` – Tab Einkauf öffnen und
  die App nach Änderungen durch Siri neu laden lassen.
- `SpeechInputChannel.swift`: Kanal `foodlog/speech` mit `SFSpeechRecognizer`
  (de-DE, `requiresOnDeviceRecognition`). Ohne Erkennung auf dem Gerät wird
  das Mikrofon ausgeblendet. Mikrofon und Spracherkennung werden erst beim
  ersten Tippen erfragt. Sprechpausen beenden die Aufnahme nicht: Schließt
  die Erkennung einen Abschnitt ab, startet sofort ein neuer, das Mikrofon
  läuft weiter. Die Abschnitte setzt `lib/domain/speech_transcript.dart`
  zusammen (auch wenn die Erkennung ihren Teiltext neu beginnt).

- `TextRecognitionChannel.swift`: Kanal `foodlog/text_recognition` mit
  `VNRecognizeTextRequest` (`.accurate`, de-DE und en-US, Sprachkorrektur)
  auf einer Hintergrund-Queue. Liefert je Bild Zeilen mit normierter Lage,
  Ursprung oben links (Vision rechnet von unten links; Umrechnung in
  `topLeftBox`, getestet in `RunnerTests`). Steht der Text im Bild quer
  oder auf dem Kopf, dreht `TextRotation` die Lagen in Leserichtung. Die
  Lesereihenfolge (Spalten, Tabellen, Absätze, hängender Einzug umbrochener
  Zutaten) bildet `lib/domain/text_layout.dart`, die Zuordnung zu den
  Rezeptfeldern `lib/domain/recipe_text_parser.dart` (auch Zutatenlisten
  ohne Überschrift, ein Schritt je Absatz, Einleitung und Hinweise wie
  „TIP“ oder „VEGAN VERSION“ als Notiz). Ohne Kanal (z. B. Android) wird
  „Aus Foto oder Screenshot“ ausgeblendet.
- `DocumentScanner.swift`: Methoden `scanAvailability` und `scanDocument` im
  selben Kanal. Zeigt `VNDocumentCameraViewController` über dem
  Flutter-ViewController, schreibt höchstens 6 Seiten einzeln als JPEG
  (`completeFileProtection`) in den temporären Ordner und liefert
  `{paths, pageCount}`; Abbrechen liefert `nil`, verweigerte Kamera den Code
  `camera_denied`. Ohne Dokumentenscanner (z. B. Simulator) wird
  „Kochbuchseite scannen“ ausgeblendet. Begrenzung und Dateinamen
  (`DocumentScanPages`) sind in `RunnerTests` getestet.

Neue Schemaversionen müssen in `ShoppingListWriter.schemaVersion` und bei
geänderten Tabellen auch im Swift-Code nachgezogen werden.

### Auf dem Mac prüfen

1. `flutter build ios` bzw. in Xcode bauen; Tests mit Cmd+U (enthält die
   Swift-Tests in `RunnerTests`).
2. App auf dem iPhone einmal öffnen (legt die Datenbank an).
3. Siri (Sprache Deutsch): „Zur FoodLog-Einkaufsliste hinzufügen“ → Siri
   fragt „Was soll auf die Einkaufsliste?“ → „Milch, 2 Eier und Tomaten“ →
   Antwort „Milch, Eier und Tomaten stehen auf deiner Einkaufsliste.“
   Danach in der App prüfen: drei Artikel in den richtigen Abteilungen;
   „Milch“ ein zweites Mal hinzufügen ergibt keinen doppelten Eintrag.
4. Dasselbe bei geöffneter App auf dem Tab Einkauf: die Artikel erscheinen
   sofort.
5. „FoodLog-Einkaufsliste öffnen“ bei beendeter und bei geöffneter App.
6. Kurzbefehle-App: beide Kurzbefehle erscheinen unter FoodLog.
7. Mikrofon in der Einkaufsliste: Erlaubnisdialoge beim ersten Tippen,
   „Ich höre zu …“, Ende nach 2 s Stille, Auswahl vor dem Übernehmen,
   Ablehnen → Hinweis mit „Einstellungen öffnen“. Im Flugmodus muss die
   Erkennung weiter funktionieren.
8. Rezepte → „+“ → „Aus Foto oder Screenshot“ im Flugmodus: Screenshot eines
   Rezepttexts, ein Foto einer Kochbuchseite (auch zweispaltig ohne
   Überschriften mit Einleitung und eingerückten Folgezeilen der Zutaten,
   auch im Querformat aufgenommen) und zwei Screenshots nacheinander.
   Erwartet:
   Editor mit Hinweis „Automatisch erkannt – bitte prüfen.“, Zutaten und
   Schritte in richtiger Reihenfolge, nichts gespeichert bis „Speichern“.
   Ein Bild ohne Text ergibt „Auf dem Bild wurde kein Text erkannt.“
9. Rezepte → „+“ → „Kochbuchseite scannen“ im Flugmodus: Kameradialog beim
   ersten Mal (Text nennt Rezeptfotos und Kochbuchseiten), eine Seite und
   zwei Seiten scannen, „Sichern“. Erwartet: Editor vorbefüllt, Reihenfolge
   der Seiten stimmt, zweispaltige Seite richtig gelesen. Abbrechen im
   Scanner ändert nichts und zeigt keine Meldung. 8 Seiten scannen → Hinweis
   „Ausgewertet wurden die ersten 6 von 8 Seiten.“ Im Foto-Sheet des Editors
   „Erstes Bild der Übernahme“ wählen → erste Seite wird Rezeptfoto. Kamera
   in den Einstellungen verbieten → Hinweis statt Scanner. Nach dem Schließen
   des Editors liegen keine `foodlog-scan-*.jpg` mehr im Ordner `tmp` der App.
10. Seite eines englischsprachigen Kochbuchs scannen (US-Rezept mit cups,
    sticks und °F, dazu ein britisches mit g und „gas mark“). Erwartet:
    Hinweis „Englisches Rezept erkannt.“; beim US-Rezept „Mengen in g/ml
    umgerechnet.“ (z. B. „1 cup flour“ → „120 g flour“, „350°F“ → „175 °C“),
    Schalter „Mengen umrechnen“ zeigt die Original-Mengen und wieder zurück;
    beim britischen Rezept kein Schalter. Ein deutsches Rezept zeigt keinen
    der neuen Hinweise.
11. Englisches Rezept übernehmen, „Ins Deutsche übersetzen“ tippen. Beim ersten Mal ohne geladenes Sprachpaket:
    Systemdialog zum Laden (Englisch–Deutsch) erscheint; ablehnen ändert nichts
    und zeigt keine Meldung, erneut tippen und laden. Erwartet: „Wird übersetzt
    …“ (Abbrechen möglich), danach Hinweis „Ins Deutsche übersetzt – bitte
    prüfen.“, Titel, Zutatennamen, Schritte, Notizen und „Nicht zugeordnet“ auf
    Deutsch, Mengen unverändert („180 g all-purpose flour“ → „180 g
    Weizenmehl“, „2 tbsp“ → „2 EL“). „Mengen umrechnen“ funktioniert weiter,
    „Original anzeigen“ zeigt wieder Englisch; vorher bearbeitete Zeilen
    bleiben, wie sie sind. Danach im Flugmodus wiederholen: Übersetzung
    funktioniert offline.

## Projektstruktur

```
lib/
  app/            App, Tab-Leiste, Theme, Datenschutzerklärung
  data/           Datenbank, Schema-Migrationen, Speicherklassen, Fotodateien
    models/       Datenklassen (Rezept, Vorrat, Einkauf)
  domain/         Fachlogik ohne Oberfläche: Einheiten, Mengen-Parser,
                  Skalierung und Rundung, Vorratsabgleich, Rezepttext-
                  Erkennung (Zeilenordnung und Zuordnung)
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
