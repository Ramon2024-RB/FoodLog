# FoodLog 1.0 – Design-Vorgaben

Verbindliche Gestaltungs- und Bedienvorgaben für Version 1.0. Bei Widerspruch zum bestehenden Code
gilt dieses Dokument.

## 1. Grundsätze

- **Plattform:** nur iPhone, nur Hochformat (`SystemChrome.setPreferredOrientations([portraitUp])`).
- **Aussehen:** vollständig iOS (Cupertino). `CupertinoApp` statt `MaterialApp`. Material-Widgets nur,
  wenn es keinen Cupertino- oder `widgets`-Ersatz gibt; jede Ausnahme im Code kurz begründen.
- **Erscheinungsbild:** folgt der Systemeinstellung (hell/dunkel), kein eigener Schalter in der App.
- **Akzentfarbe:** Grün. Sonst nur iOS-Systemfarben. Keine eigenen Schatten, keine Verläufe in der App.
- **Icons:** ausschließlich `CupertinoIcons`.
- **Sprache:** Deutsch, Du-Form, kurze Sätze, keine Fachbegriffe. Datumsformat `de_DE`
  („Mo., 8. Dez.“), Mengen mit Komma („0,5 l“).
- **Daten:** alles lokal. Keine Anmeldung, keine Konten, keine Netzwerkfunktionen.

## 2. Design-Tokens

### 2.1 Farben (`CupertinoDynamicColor`, hell / dunkel)

Systemfarben direkt aus `CupertinoColors` verwenden und mit `CupertinoDynamicColor.resolve` auflösen.

| Rolle | Quelle / hell | dunkel | Verwendung |
|---|---|---|---|
| Hintergrund | `systemGroupedBackground` | (System) | Seiten mit Listen |
| Fläche | `secondarySystemGroupedBackground` | (System) | Listenzeilen, Karten |
| Text | `label` | (System) | Haupttext |
| Text sekundär | `secondaryLabel` | (System) | Untertitel, Mengen, Datum |
| Text tertiär | `tertiaryLabel` | (System) | Platzhalter, erledigte Einträge |
| Trennlinie | `separator` | (System) | Listen |
| Füllung | `tertiarySystemFill` | (System) | Suchfeld, Stepper, Chips |
| `accent` | `#1F7A4A` | `#30D158` | Tönung, Links, Haken, Tab aktiv |
| `accentSoft` | `#E4F3EA` | `#173923` | Hinterlegung „Heute“, Chips aktiv |
| `onAccent` | `#FFFFFF` | `#000000` | Text/Icon auf gefüllten Akzent-Buttons |
| `danger` | `#D70015` | `#FF6961` | Verbrauchsdatum, Löschen, Fehler |
| `dangerSoft` | `#FDE7E9` | `#3A1517` | Hinterlegung Verbrauchsdatum-Warnung |
| `warning` | `#C93400` | `#FFB340` | MHD erreicht/bald erreicht |
| `warningSoft` | `#FFF1E0` | `#3A2A12` | Hinterlegung MHD-Hinweis |

Alle Akzent-/Warnfarben erfüllen als Text auf Fläche und auf ihrer Soft-Hinterlegung mindestens 4,5 : 1.
Das bisherige `#278B55` erreicht auf Weiß nur 4,3 : 1 und entfällt. `CupertinoThemeData.primaryColor = accent`.

### 2.2 Abstände (pt)

Nur diese Werte: **4, 8, 12, 16, 20, 24**.
- Seitenrand: 16 (wie `insetGrouped`-Listen). Abstand zwischen Abschnitten: 24.
- In Zeilen: Icon ↔ Text 12, Text ↔ Untertitel 4, Zeilen-Innenabstand vertikal 12.
- Karten-Innenabstand: 16. Button-Gruppen untereinander: 12.

### 2.3 Radien (pt)

| Element | Radius |
|---|---|
| Listen-Abschnitte, Karten | 10 (System-Inset-Grouped) |
| Große Buttons (Höhe 50) | 12 |
| Rezeptbilder in Listen (56 × 56) | 8 |
| Kopfbild Rezeptdetail | 0 (randlos) |
| Chips, Badges | Kapsel (Höhe / 2) |

### 2.4 Typografie

Systemschrift (SF Pro) über `CupertinoTextThemeData`. Größen sind Basiswerte bei Textgröße 100 %;
skalieren mit `MediaQuery.textScalerOf`.

| Stil | Größe / Gewicht | Verwendung |
|---|---|---|
| Large Title | 34 / Bold | Große Navigationstitel |
| Title 1 | 28 / Bold | Rezepttitel im Detail |
| Title 2 | 22 / Bold | Name auf der Über-Seite (Kochmodus-Schritt: eigener Stil, siehe 6) |
| Headline | 17 / Semibold | Zeilentitel, Kartentitel |
| Body | 17 / Regular | Fließtext, Eingaben |
| Subheadline | 15 / Regular | Untertitel in Zeilen |
| Footnote | 13 / Regular | Abschnittsfußzeilen, Hinweise |
| Caption 1 | 12 / Medium | Badges („MHD“, „Heute“) |

Abschnittsüberschriften: Standard von `CupertinoListSection` (Footnote, Großbuchstaben nicht erzwingen).

### 2.5 Standard-Bausteine

- **Liste:** `CupertinoListSection.insetGrouped` + `CupertinoListTile` (Mindesthöhe 44, mit Untertitel 56+).
- **Primärer Button:** `CupertinoButton.filled`, Höhe 50, Radius 12, volle Breite minus 2 × 16, Text Headline.
- **Sekundärer Button:** `CupertinoButton` (nur Text, `accent`).
- **Destruktiv:** immer `danger`, immer mit Rückfrage (`CupertinoAlertDialog` bzw. `CupertinoActionSheet`).
- **Swipe-to-Delete:** von rechts, rote Fläche `danger` mit weißem Icon `CupertinoIcons.delete` + „Löschen“.
  Vollständiges Wischen löscht; Rückgängig über Hinweisleiste unten (4 s, „Rückgängig“) statt Rückfrage.
- **Kontextmenü:** `CupertinoContextMenu` per langem Druck auf Zeilen/Karten; destruktive Aktion zuletzt, rot.
- **Sheets:** `showCupertinoSheet` (volle Höhe). Navigationsleiste: links „Abbrechen“, Mitte Titel,
  rechts „Sichern“ (Semibold, deaktiviert solange Pflichtfelder fehlen).
  Bei ungesicherten Änderungen öffnet „Abbrechen“ bzw. Herunterwischen ein `CupertinoActionSheet`:
  Titel „Änderungen verwerfen?“, Aktionen „Änderungen verwerfen“ (rot), Abbrechen-Knopf „Weiter bearbeiten“.
  Ohne Änderungen schließt „Abbrechen“ sofort.
- **Datum:** `CupertinoDatePicker` (`mode: date`, Sprache Deutsch) im ausklappbaren Listenbereich
  unter der Datumszeile, nicht als Popup.
- **Mengen:** Zahlenfeld (`CupertinoTextField`, Zifferntastatur mit Komma) + Einheit als `CupertinoPicker`-Zeile.
- **Suche:** `CupertinoSearchTextField` unter dem großen Titel, Platzhalter „Suchen“.
- **Leerer Zustand:** zentriert, Icon 48 pt `tertiaryLabel`, Titel Headline, Text Subheadline
  `secondaryLabel`, darunter optional ein primärer Button. Maximal 2 Zeilen Text.
- **Haptik:** `HapticFeedback.selectionClick` beim Abhaken, `lightImpact` beim Sichern.

## 3. Navigation

`CupertinoTabScaffold` mit `CupertinoTabBar` und fünf `CupertinoTabView` (je eigener Navigationsstapel;
erneutes Tippen auf den aktiven Tab springt zur Wurzel). Unterseiten per `CupertinoPageRoute`
(Zurückwischen vom Rand). Wurzelseiten nutzen `CupertinoSliverNavigationBar` mit großem Titel,
Unterseiten `CupertinoNavigationBar` mit kleinem Titel (außer Ordner: großer Titel).

| Tab | Icon (inaktiv / aktiv) | Wurzel | Unterseiten | Sheets |
|---|---|---|---|---|
| Start | `house` / `house_fill` | Start | Jetzt kochbar, Über FoodLog | – |
| Rezepte | `book` / `book_fill` | Rezepte | Ordner, Rezeptdetail | Rezepteditor, Ordner anlegen |
| Vorrat | `archivebox` / `archivebox_fill` | Vorrat | – | Vorratseintrag |
| Einkauf | `cart` / `cart_fill` | Einkaufsliste | – | Eintrag bearbeiten |
| Plan | `calendar` / `calendar` | Essensplan | Rezeptdetail | Rezept zuweisen, Freitext, Verschieben, Vorschauen |

Der Kochmodus ist eine Vollbildseite (`fullscreenDialog: true`) über der Tab-Leiste.
„Entdecken“ entfällt ersatzlos. Kein Onboarding.

## 4. Screens

### 4.1 Start

Großer Titel „Start“. Rechts in der Leiste: `CupertinoIcons.info_circle` (Label „Über FoodLog“) → Über-Seite.
Reihenfolge der Abschnitte (jeweils `insetGrouped`, Abschnitt nur zeigen, wenn Inhalt oder sinnvoller Leerhinweis):

1. **Erste Schritte** (Karte, nur bis alle drei erledigt sind oder „Ausblenden“ getippt wurde):
   Titel „Erste Schritte“, Zeilen mit Haken-Icon (`circle` offen / `checkmark_circle_fill` `accent` erledigt):
   „Erstes Rezept anlegen“, „Vorrat erfassen“, „Etwas auf die Einkaufsliste setzen“.
   Tippen auf eine offene Zeile öffnet den passenden Editor bzw. Tab. Fußzeile: Textbutton „Ausblenden“.
   Sind alle drei erledigt: Karte zeigt einmalig „Alles bereit. Viel Freude beim Kochen!“ und verschwindet
   beim nächsten Öffnen.
2. **Heute geplant:** Zeilen „Mittag“ / „Abend“ mit Rezept- oder Freitexttitel; Tippen → Rezeptdetail.
   Leer: Zeile „Noch nichts geplant“ + Chevron → Tab Plan.
3. **Läuft bald ab:** bis 5 Einträge (Verbrauchsdatum ≤ 2 Tage, MHD ≤ 3 Tage, Abgelaufenes zuerst),
   Darstellung wie Vorratszeile (4.4). Fußzeile „Alle im Vorrat anzeigen“. Leer: Abschnitt ausblenden.
4. **Jetzt kochbar:** bis 3 Rezepte, bei denen alle Zutaten vorrätig sind; Untertitel „Alles da“
   bzw. „Fehlt: 1 Zutat“ (nur bis 1 fehlende Zutat). Zeile „Alle anzeigen“ → Seite „Jetzt kochbar“
   (gleiche Zeilen, Abschnitte „Alles da“ und „Fast alles da“). Leer: „Mit deinem Vorrat passt gerade
   kein Rezept.“
5. **Einkaufsliste:** Zeile „12 Artikel offen“ + Chevron → Tab Einkauf; darunter die ersten 3 Artikel.
   Leer: „Die Einkaufsliste ist leer.“

### 4.2 Rezepte

- Großer Titel „Rezepte“, Suchfeld, rechts `plus` (Label „Neues Rezept“) → Rezepteditor.
- Abschnitt **„Ordner“**: Zeile „Alle Rezepte“ (Anzahl rechts), dann Ordner alphabetisch mit
  `folder`-Icon und Anzahl; letzte Zeile „Neuer Ordner“ (`folder_badge_plus`, `accent`) →
  `CupertinoAlertDialog` mit Textfeld, Buttons „Abbrechen“ / „Anlegen“.
  Kontextmenü Ordner: „Umbenennen“, „Löschen“ (Rückfrage: „Ordner löschen? Die Rezepte bleiben erhalten.“).
- Abschnitt **„Zuletzt geändert“**: die 5 jüngsten Rezepte.
- Bei aktiver Suche: Ordnerabschnitte ausblenden, Trefferliste über Titel und Zutaten.
- **Rezeptzeile:** Bild 56 × 56 Radius 8 (ohne Bild: Fläche `tertiarySystemFill` mit Icon `book`),
  Titel Headline (max. 2 Zeilen), Untertitel „30 Min. · 4 Portionen“. Swipe-to-Delete. Kontextmenü:
  „Kochmodus“, „Zum Plan hinzufügen“, „In Ordner verschieben“, „Löschen“.
- **Ordnerseite:** großer Titel = Ordnername, Suchfeld, Rezeptzeilen. Leer: Icon `folder`,
  „Noch keine Rezepte in diesem Ordner“, „Lege ein Rezept an oder verschiebe eins hierher.“
- Leer (gar keine Rezepte): Icon `book`, „Noch keine Rezepte“, „Sammle deine Lieblingsgerichte an
  einem Ort.“, Button „Rezept anlegen“. Keine Treffer: „Keine Treffer für „…““.

### 4.3 Rezeptdetail und Rezepteditor

**Detail** (eigene Seite, kleiner Titel erscheint erst beim Scrollen):
- Kopfbild randlos 4:3 (nur wenn vorhanden), darunter 16 Abstand, Titel Title 1.
- Metazeile Subheadline `secondaryLabel`: Icon `clock` „30 Min.“, Ordnername.
- **Ergibt-Stepper:** Zeile „Ergibt“ mit Wert und Einheit („4 Portionen“, „12 Stück“, „1 Kuchen“) und
  Minus/Plus (je 44 × 44). Mengen aller Zutaten rechnen live um; Hinweis „Mengen umgerechnet“ in
  Footnote, solange vom Original abgewichen wird, mit Textbutton „Zurücksetzen“.
- **Zutaten:** je Zutatengruppe ein Abschnitt mit Gruppentitel als Überschrift (ohne Gruppe: „Zutaten“).
  Zeile: Menge rechtsbündig in fester Spalte (Breite 30 % der Zeile), Name links. Vorratsstatus als Icon
  am Zeilenende: `checkmark_circle_fill` `accent` „vorrätig“, `exclamationmark_circle` `warning`
  „zu wenig“, `circle` `tertiaryLabel` „fehlt“, `questionmark_circle` `secondaryLabel` „bitte prüfen“.
  Unter den Zutaten Textbutton „Fehlende auf die Einkaufsliste“ → Vorschau-Sheet (wie 4.6, Wochenzutaten).
- **Zubereitung:** nummerierte Schritte (Nummer Headline `accent`, Text Body), 12 Abstand zwischen Schritten.
- Fixiert am unteren Rand über Safe Area: primärer Button „Kochmodus starten“ (`play_fill`).
- Leiste rechts: „Bearbeiten“ und `ellipsis_circle` mit Aktionen „Zum Plan hinzufügen“,
  „In Ordner verschieben“, „Gekocht“ (→ Vorratsabzug-Vorschau, 4.6), „Löschen“.

**Editor** (Sheet, Titel „Neues Rezept“ / „Rezept bearbeiten“, Pflichtfeld: Titel):
1. Foto: Fläche 4:3 mit „Foto hinzufügen“ → Action Sheet „Foto aufnehmen“, „Aus Fotos wählen“,
   ggf. „Foto entfernen“ (rot).
2. Abschnitt: Titel (Platzhalter „z. B. Gemüsecurry“), Ordner (Auswahlzeile), Zubereitungszeit (Minuten).
3. „Ergibt“: Zahl + Einheit-Picker mit genau **Portionen / Stück / Kuchen**.
4. Abschnitt „Zutaten“: Zeilen mit Menge, Einheit, Name. Unter der Liste zwei Textbuttons:
   „Zutat hinzufügen“ und „Zwischenüberschrift hinzufügen“. Zwischenüberschriften erscheinen als
   Zeile in Headline mit Platzhalter „z. B. Für den Teig“; folgende Zutaten gehören zu dieser Gruppe.
   Umsortieren über Ziehgriff (`line_horizontal_3`, rechts), Löschen per Wischen.
5. Abschnitt „Zubereitung“: mehrzeilige Felder pro Schritt, „Schritt hinzufügen“, Umsortieren wie oben.
6. Abschnitt „Notizen“: mehrzeiliges Feld.

### 4.4 Vorrat

- Großer Titel „Vorrat“, Suchfeld, rechts `plus` (Label „Vorrat hinzufügen“).
- Abschnitte in dieser Reihenfolge (leere Abschnitte ausblenden): „Nicht mehr verzehren“,
  „Bald verbrauchen“, „Vorrat“ (alphabetisch), „Immer im Haus – aufgebraucht“.
- **Zeile:** Name Headline, Untertitel Menge („500 g“). Rechts Datums-Badge (Kapsel, Caption 1):

| Zustand | Badge-Text | Farbe | Zusatz |
|---|---|---|---|
| Verbrauchsdatum überschritten | „Nicht mehr verzehren“ | `onAccent` auf `danger` gefüllt | Icon `exclamationmark_octagon_fill`, Zeile `dangerSoft` hinterlegt |
| Verbrauchsdatum heute / morgen | „Heute verbrauchen“ / „Morgen verbrauchen“ | `danger` auf `dangerSoft` | – |
| Verbrauchsdatum ≤ 2 Tage | „Verbr. bis Mi.“ | `danger` auf `dangerSoft` | – |
| MHD überschritten | „MHD abgelaufen“ | `warning` auf `warningSoft` | Untertitel: „Oft noch gut – prüfen“ |
| MHD ≤ 3 Tage | „MHD Fr.“ | `warning` auf `warningSoft` | – |
| sonst | „MHD 12.01.“ / „Verbr. 12.01.“ | `secondaryLabel`, ohne Fläche | – |

  Die Kurzform „Verbr.“ / „MHD“ steht immer im Badge, damit der Unterschied ohne Farbe erkennbar ist.
- Grundvorrat-Einträge tragen vor dem Namen `pin_fill` (12 pt, `secondaryLabel`).
- Wischen von links: „Aufgebraucht“ (`accent`). Bei Grundvorrat: setzt Menge 0 und den Artikel automatisch
  auf die Einkaufsliste (Hinweisleiste „Auf die Einkaufsliste gesetzt · Rückgängig“). Wischen von rechts: Löschen.
- **Vorratseintrag** (Sheet „Vorrat hinzufügen“ / „Vorrat bearbeiten“, Pflichtfeld: Name):
  Name; Menge + Einheit; Segment-Control „Haltbarkeit“: **Verbrauchsdatum | MHD | Keins**
  (Standard MHD); Datumszeile mit ausklappbarem Picker. Fußzeile je nach Auswahl:
  Verbrauchsdatum: „Für leicht verderbliche Lebensmittel wie Hackfleisch oder Fisch. Nach Ablauf nicht mehr
  essen.“ – MHD: „Nach Ablauf oft noch genießbar. Aussehen, Geruch und Geschmack prüfen.“
  Abteilung (Auswahlzeile, Liste aus 4.5). Schalter „Immer im Haus“, Fußzeile: „Fehlt der Artikel,
  setzt FoodLog ihn auf die Einkaufsliste.“
- Leer: Icon `archivebox`, „Dein Vorrat ist leer“, „Erfasse, was du zu Hause hast. FoodLog erinnert dich,
  bevor etwas abläuft.“, Button „Vorrat hinzufügen“.

### 4.5 Einkaufsliste

- Großer Titel „Einkauf“. Rechts `ellipsis_circle` mit „Erledigte entfernen“, „Alle Artikel löschen“ (rot, Rückfrage).
- **Eingabezeile** oben (eigener Abschnitt): Textfeld „Artikel hinzufügen“, Eingabetaste fügt hinzu und
  behält den Fokus. Rechts im Feld Mikrofon-Button (siehe unten). Mengenangabe im Text wird erkannt
  („2 l Milch“ → Menge „2 l“, Name „Milch“).
- **Abschnitte nach Abteilung**, feste Reihenfolge (leere ausblenden): Obst & Gemüse · Brot & Backwaren ·
  Kühlregal · Fleisch & Fisch · Tiefkühl · Vorratsschrank · Gewürze & Backzutaten · Getränke ·
  Drogerie & Haushalt · Sonstiges. Abteilung wird aus bekannten Artikeln übernommen, sonst „Sonstiges“.
  Kontextmenü Artikel: „Bearbeiten“, „Abteilung ändern“, „Löschen“.
- **Zeile:** links Kreis-Haken (`circle` / `checkmark_circle_fill` `accent`), Tapfläche 44 × 44; Name Body,
  Menge rechts `secondaryLabel`. Abgehakt: Text `tertiaryLabel` durchgestrichen, wandert nach 1 s in den
  einklappbaren Abschnitt „Erledigt (n)“ am Ende.
- Abschnitt **„Immer im Haus – fehlt“** (vor „Erledigt“): Grundvorrat-Artikel mit Menge 0, die nicht auf
  der Liste stehen; Zeile mit `plus_circle` `accent` „Hinzufügen“.
- „Erledigte entfernen“ → Action Sheet: „In den Vorrat übernehmen“, „Nur entfernen“, „Abbrechen“.
- **Mikrofon:** Icon `mic` (Label „Spracheingabe“) 44 × 44. Nur sichtbar, wenn Spracherkennung auf dem
  Gerät für Deutsch verfügbar ist; sonst ausgeblendet (kein ausgegrauter Knopf). Während der Aufnahme:
  Icon `mic_fill` in `danger`, Feld zeigt Live-Text, Platzhalter „Ich höre zu …“. Ende per erneutem Tippen
  oder nach 2 s Stille. Mehrere Artikel („Milch, Eier und Butter“) werden getrennt und als Vorschau-Chips
  über dem Feld gezeigt; „Hinzufügen“ übernimmt alle, Tippen auf einen Chip entfernt ihn.
- **Siri-Kurzbefehl** „Zur FoodLog-Einkaufsliste hinzufügen“: Rückfrage „Was soll auf die Liste?“,
  Bestätigung „Milch steht auf der Einkaufsliste.“ Gleiche Trennlogik wie Mikrofon.
- Berechtigungstexte: Mikrofon „FoodLog nutzt das Mikrofon, damit du Artikel per Sprache auf die
  Einkaufsliste setzen kannst.“ – Spracherkennung „Deine Sprache wird nur auf diesem iPhone erkannt und
  nicht übertragen.“
- Leer: Icon `cart`, „Alles erledigt“, „Füge Artikel hinzu – per Tastatur oder Sprache.“

### 4.6 Essensplan

- Großer Titel „Plan“, rechts Textbutton „Heute“ (deaktiviert, wenn die aktuelle Woche sichtbar ist).
- **Wochenleiste** unter dem Titel: `chevron_left` (Label „Vorherige Woche“), Mitte „KW 50 · 8.–14. Dez.“
  (Headline), `chevron_right` (Label „Nächste Woche“). Horizontales Wischen über die Liste blättert ebenfalls.
- **Je Tag ein Abschnitt** Mo–So, Überschrift „Montag, 8. Dez.“; der heutige Tag zusätzlich mit Badge
  „Heute“ (`accent` auf `accentSoft`). Je Abschnitt genau zwei Zeilen **Mittag** und **Abend**:
  - leer: links „Mittag“ `secondaryLabel`, rechts `plus` `accent` (Label „Mittag am Montag planen“).
    Tippen → Action Sheet „Rezept wählen“, „Freitext eingeben“, „Abbrechen“.
  - Rezept: links Tageszeit klein (Footnote) über Rezepttitel (Headline), rechts „4 Port.“ und Mini-Bild 40 × 40.
    Tippen → Rezeptdetail mit den geplanten Portionen.
  - Freitext: Titel kursiv, ohne Bild.
  - gekocht: `checkmark_circle_fill` `accent` vor dem Titel, Text `secondaryLabel`.
- Kontextmenü Eintrag: „Rezept öffnen“, „Gekocht“, „Portionen ändern“, „Verschieben …“, „Löschen“.
  Swipe-to-Delete ohne Rückfrage (mit Rückgängig).
- **Rezept zuweisen** (Sheet „Rezept wählen“): Suchfeld (Fokus beim Öffnen), Rezeptliste, darunter nach
  Auswahl Zeile „Portionen“ mit Stepper (Start: „Ergibt“ des Rezepts). „Sichern“ rechts oben.
- **Freitext** (`CupertinoAlertDialog` mit Textfeld): Titel „Freitext“, Vorschlags-Chips „Reste“,
  „Auswärts“, „Bestellt“; Buttons „Abbrechen“ / „Sichern“.
- **Verschieben** (Sheet „Verschieben“): `CupertinoPicker` mit zwei Spalten (Tag der sichtbaren und
  folgenden Woche | Mittag/Abend). Ist das Ziel belegt: Rückfrage „Ersetzen?“ mit „Ersetzen“ (rot) /
  „Tauschen“ / „Abbrechen“.
- **Wochenzutaten:** unter dem Sonntag primärer Button „Zutaten der Woche auf die Einkaufsliste“
  (deaktiviert ohne Rezepte). → Sheet „Zutaten der Woche“: Liste zusammengefasster Zutaten nach Abteilung,
  jede Zeile mit Haken (Standard an). Vorab abgewählt und mit Untertitel versehen: bereits vorrätig
  („Im Vorrat: 500 g“), Grundvorrat („Immer im Haus“), schon auf der Liste („Steht schon drauf“).
  Rechts oben „Hinzufügen (12)“, links „Abbrechen“. Danach Hinweisleiste „12 Artikel hinzugefügt“.
- **Gekocht / Vorratsabzug:** „Gekocht“ öffnet Sheet „Aus dem Vorrat abziehen“: Zeile je Zutat mit Haken,
  Text „Mehl  −250 g“, Untertitel „Danach: 750 g“; nicht im Vorrat geführte Zutaten im Abschnitt
  „Nicht im Vorrat“ ohne Haken. Würde ein Grundvorrat-Artikel auf 0 fallen: Untertitel „Kommt auf die
  Einkaufsliste“. Buttons „Abbrechen“ / „Abziehen“. Danach Eintrag als gekocht markieren.
- Leere Woche: Abschnitte bleiben sichtbar (leere Zeilen sind der Einstieg); zusätzlich oben Fußzeile
  „Tippe auf +, um ein Gericht zu planen.“ nur, solange noch nie geplant wurde.

### 4.7 Über FoodLog / Datenschutz

Unterseite, kleiner Titel „Über FoodLog“. App-Icon 80 × 80 (Radius 18) zentriert, darunter „FoodLog“
(Title 2) und „Version 1.0 (Build n)“ (Footnote).
Abschnitt „Datenschutz“, Text Body:
„Alle Daten bleiben auf diesem iPhone. FoodLog hat kein Konto, keine Cloud, keine Werbung und kein
Tracking. Spracheingaben werden nur auf dem Gerät erkannt. Fotos werden nur in FoodLog gespeichert.“
Abschnitt „Hinweis“: „Die Angaben zur Haltbarkeit ersetzen nicht die eigene Prüfung der Lebensmittel.“

## 5. Texte für Dialoge (Auswahl)

| Anlass | Titel | Text | Buttons |
|---|---|---|---|
| Rezept löschen | „Rezept löschen?“ | „Es wird auch aus dem Plan entfernt.“ | „Löschen“ (rot), „Abbrechen“ |
| Ordner löschen | „Ordner löschen?“ | „Die Rezepte bleiben erhalten.“ | „Löschen“ (rot), „Abbrechen“ |
| Liste leeren | „Alle Artikel löschen?“ | – | „Alle löschen“ (rot), „Abbrechen“ |
| Kochmodus beenden | „Kochmodus beenden?“ | – | „Beenden“, „Gekocht“, „Weiter kochen“ |
| Speichern fehlgeschlagen | „Nicht gesichert“ | „Bitte versuche es noch einmal.“ | „OK“ |

## 6. Kochmodus

- Vollbild, Hintergrund `systemBackground`, Bildschirm bleibt an (Wake Lock) solange geöffnet.
- **Kopfleiste:** links „Fertig“ (→ Dialog „Kochmodus beenden?“ ab Schritt 2), Mitte „Schritt 3 von 8“
  (Headline), rechts „Zutaten“ (`list_bullet`) → halbhohes Sheet mit Zutatenliste in aktueller Portionszahl,
  abhakbar (Haken nur für die Sitzung).
- **Fortschritt:** unter der Kopfleiste Balken Höhe 4, Radius 2, `accent` auf `tertiarySystemFill`.
- **Schritttext:** 28 pt Regular (`label`), Zeilenabstand 1,3, linksbündig, Rand 24, vertikal scrollbar
  bei langen Texten. Skaliert mit Dynamic Type. Im Text genannte Mengen fett.
- **Zutaten des Schritts:** werden Zutaten im Text genannt, darunter als Liste in Body `secondaryLabel`.
- **Timer:** Zeitangaben im Text („10 Minuten“, „1 Std.“) erzeugen Button „Timer 10:00“ (`timer`,
  sekundär, Höhe 44). Laufender Timer als Kapsel oben unter dem Fortschritt („Schritt 3 · 07:42“, Tippen =
  Pause/Fortsetzen, Kontextmenü „Abbrechen“), mehrere Timer nebeneinander. Bei Ablauf: Haptik + Ton,
  Kapsel `danger`, Text „Zeit um“. Zusätzlich lokale Mitteilung (auch bei gesperrtem Bildschirm):
  Titel „Timer abgelaufen“, Text „<Rezeptname> · Schritt 3“. Erlaubnis für Mitteilungen erst beim ersten
  Start eines Timers erfragen, nie beim App-Start. Ohne Erlaubnis läuft der Timer nur in der App.
- **Navigation:** unten zwei Buttons nebeneinander, Höhe 56, Abstand 12: „Zurück“ (grau, `tertiarySystemFill`)
  und „Weiter“ (primär). Im letzten Schritt wird „Weiter“ zu „Fertig gekocht“ → Vorratsabzug-Sheet (4.6).
  Wischen links/rechts wechselt ebenfalls den Schritt.
- Rezept ohne Schritte: „Für dieses Rezept sind keine Schritte hinterlegt.“ + Button „Rezept bearbeiten“.

## 7. Barrierefreiheit

- **Tapflächen:** mindestens 44 × 44 pt, auch für Haken, Stepper, Mikrofon, Chevrons.
- **Dynamic Type:** alle Texte skalieren bis 310 % (`textScaler`), nichts abschneiden; Titel dürfen
  umbrechen. Ab Skalierung > 1,35 stehen Zeilen mit rechtem Zusatz (Menge, Badge) untereinander statt
  nebeneinander; Kochmodus-Buttons stehen ab dann übereinander.
- **Kontrast:** Text mindestens 4,5 : 1, große Schrift und Icons 3 : 1 (siehe 2.1). Status nie nur über Farbe
  (Badge-Text, Icon-Form). „Kontrast erhöhen“ respektieren: dann `danger`/`warning` mit `separator`-Rahmen 1 pt.
- **Bewegung reduzieren:** keine Wisch-/Abhak-Animationen, nur Überblenden.
- **VoiceOver** (`Semantics`): Reihenfolge = Lesereihenfolge; dekorative Bilder ausblenden.
  - Einkaufsartikel: „Milch, 2 Liter, nicht erledigt“, Hinweis „Doppeltippen zum Abhaken“.
  - Vorrat: „Hackfleisch, 500 Gramm, Verbrauchsdatum überschritten, nicht mehr verzehren“.
  - Plan: „Montag, Mittag, Gemüsecurry, 4 Portionen“ bzw. „Montag, Mittag, nicht geplant“.
  - Stepper: „Ergibt, 4 Portionen“, Aktionen „Erhöhen“ / „Verringern“ (adjustable).
  - Kochmodus: „Schritt 3 von 8“ als Überschrift; Schrittwechsel kündigt den neuen Text an;
    Timer-Ablauf als Ansage „Timer Schritt 3 abgelaufen“.
  - Wisch- und Kontextmenü-Aktionen zusätzlich als `customSemanticsActions` anbieten.
  - Nur-Icon-Buttons: Labels wie in den Abschnitten oben angegeben.

## 8. App-Icon

Flach, keine Textur, kein Schatten, keine Transparenz, kein Text. Quadrat 1024 × 1024 px ohne eigene
Eckenrundung (iOS maskiert). Koordinaten in px (Prozent von 1024), Ursprung oben links.
Zum Zeichnen mit PIL in 4096 px (alle Werte × 4) rendern und mit LANCZOS auf 1024 px verkleinern.

| Element | Geometrie | Farbe |
|---|---|---|
| Hintergrund | ganze Fläche, linearer Verlauf senkrecht: oben (y = 0) → unten (y = 1024) | `#5ED08C` → `#1E7A47` |
| Brett-Körper | Rechteck x 225–799 (22,0–78,0 %), y 307–860 (30,0–84,0 %), Radius 123 (12,0 %) | `#FFFFFF` |
| Brett-Griff | Rechteck x 430–594 (42,0–58,0 %), y 184–348 (18,0–34,0 %), Radius 82 (8,0 %), mit Körper vereinigt | `#FFFFFF` |
| Griffloch (Aussparung) | Kreis Mitte (512, 240) (50,0 %/23,4 %), r 30 (2,9 %) | Hintergrund sichtbar |
| Gabel-Stiel (Aussparung) | Rechteck x 401–437, y 560–790, Radius 18 | Hintergrund sichtbar |
| Gabel-Kopf (Aussparung) | Rechteck x 371–467, y 470–580; obere Ecken Radius 0, untere Radius 40 | Hintergrund sichtbar |
| Gabel-Zinken (Aussparung) | 4 Rechtecke, je Breite 16, y 390–480, Radius 8 oben; x 371–387, 397–413, 423–439, 449–465 | Hintergrund sichtbar |
| Messer-Klinge (Aussparung) | Rechteck x 580–628, y 390–610; Ecke oben rechts Radius 48, übrige Radius 6 | Hintergrund sichtbar |
| Messer-Griff (Aussparung) | Rechteck x 586–622, y 600–790, Radius 18 | Hintergrund sichtbar |
| Blatt | Pfad `M 640 290 Q 700 120 860 130 Q 830 290 640 290 Z` | `#C8F5D6` |
| Blattader | Linie (668, 268) → (812, 166), Breite 12, runde Enden | `#5BBF84` |

Hinweise:
- „Aussparung“ heißt: die Fläche wird aus dem weißen Brett entfernt, der Verlauf scheint durch
  (PIL: Brettmaske zeichnen, Aussparungen mit 0 in die Maske, dann Weiß über Maske einfügen).
- Zinken und Gabel-Kopf überlappen bei y 470–480 und bilden eine Form.
- Alle Elemente liegen innerhalb 10–90 % der Fläche (Sicherheitsabstand für Maske und kleine Größen).
- Prüfen in 60 × 60, 120 × 120 und 180 × 180 px: Besteck muss als Gabel und Messer erkennbar bleiben.
- Ausgabe: `icon-1024.png`, RGB ohne Alphakanal; weitere Größen erzeugt das Build-Werkzeug.

### 8.1 Varianten Dunkel und Getönt (iOS 18+)
- **Dunkel:** Hintergrund Verlauf `#16301F` → `#0B1A11` (gleiche Richtung wie hell), Brett `#30D158`,
  Aussparungen und Blatt wie hell (Blatt `#A8E6C1`). Datei `icon-1024-dark.png`, mit Alphakanal erlaubt.
- **Getönt:** Graustufen-Bild: Hintergrund transparent, Brett Weiß, Blatt 60 % Grau; iOS färbt selbst ein.
  Datei `icon-1024-tinted.png`.
- Im Asset-Katalog als `appearances` (`luminosity: dark` bzw. `tinted`) des 1024er-Eintrags hinterlegen.

## 9. Festgelegte Entscheidungen (Stand 1.0)
- Kochmodus-Timer melden sich zusätzlich per lokaler Mitteilung (siehe 6).
- App-Icon in hell, dunkel und getönt (siehe 8, 8.1).
- Über-Seite: Version, Datenschutztext, Haltbarkeitshinweis. Impressum und Kontakt erst, wenn die Angaben
  feststehen.
- Reihenfolge der Abteilungen in der Einkaufsliste ist in 1.0 fest; eigenes Umsortieren folgt später.

