# FoodLog – Designvorgaben „Frische Küche“

Verbindliche Umsetzungsvorgaben für Version 1.0; sie ersetzen die frühere Cupertino-Vorgabe vollständig.
Aufbau und Bausteine folgen den anderen Apps desselben Anbieters (Material-Basis mit eigenen Tokens, große
Titel, gruppierte Karten, schwebende Tab-Leiste, im Folgenden „Schwester-App“). Eigene Identität: Grün,
frisch, hell und aufgeräumt wie eine saubere Arbeitsfläche.

- Maße in pt, Farben als sRGB-Hex. Nur iPhone, nur Hochformat (`DeviceOrientation.portraitUp`).
- Sprache: Deutsch, Du-Form, kurze Sätze, keine Fachbegriffe. Datum `de_DE` („Mi., 10. Dez.“), Mengen mit
  Komma („0,5 l“). Alle Daten lokal: kein Konto, keine Cloud, kein Netzwerk.

## 1. Theme-Grundlagen

Oberfläche ausschließlich mit `package:material_ui` (`MaterialApp`, Material 3). Keine Cupertino-Widgets,
keine `CupertinoIcons`. Dateien: `lib/app/theme/foodlog_colors.dart` (`ThemeExtension<FoodLogColors>`,
`FoodLogRadius`) und `lib/app/theme/foodlog_theme.dart` (`FoodLogTheme.light()/dark()`), Aufbau 1:1 wie
das Theme der Schwester-App. Keine Hex-Werte in Screens, nur Tokens.

### 1.1 Farb-Tokens

| Token | Hell | Dunkel | Verwendung |
|---|---|---|---|
| `background` | `#F3F6EF` | `#0F1612` | Seitenhintergrund |
| `surface` | `#FDFEFB` | `#18211B` | Karten, Gruppen, Zeilen, Tab-Leiste |
| `surfaceRaised` | `#FFFFFF` | `#1F2A23` | Dialoge, Bottom Sheets, Menüs |
| `ink` | `#17261C` | `#E5EEE7` | Haupttext |
| `inkSecondary` | `#55645A` | `#A0B2A6` | Nebentext, Mengen, inaktive Tabs, Platzhalter |
| `primary` | `#1E7A47` | `#6FD49A` | Akzent, aktive Tabs, Buttons, Haken, Links |
| `onPrimary` | `#FFFFFF` | `#06210F` | Text/Icons auf `primary` |
| `primarySoft` | `#DDF0E2` | `#1D3A28` | Icon-Kacheln, Chips, Badge „Heute“, Kreis in leeren Zuständen |
| `onPrimarySoft` | `#166038` | `#9FE3B8` | Text/Icons auf `primarySoft` |
| `fresh` | `#4FBF7F` | `#4FBF7F` | Nur Deko, nie Text oder Bedienelement |
| `leaf` | `#C8F5D6` | `#9FE3B8` | Nur Deko |
| `warning` | `#9A4A00` | `#FFB86B` | MHD-Hinweise (Text und Icon) |
| `warningSoft` | `#FCEBD7` | `#3A2A14` | Hinterlegung MHD-Badge |
| `error` | `#B3261E` | `#FFB4AB` | Verbrauchsdatum, Löschen, Fehler, Aufnahme läuft |
| `onError` | `#FFFFFF` | `#690005` | Text auf gefülltem `error` |
| `errorSoft` | `#FBE1DE` | `#3B1D1A` | Hinterlegung Verbrauchsdatum-Badge und -Zeile |
| `line` | `#DDE4DA` | `#2A352E` | Trennlinien, Ränder, Fortschritts-Hintergrund |
| `scrim` | `#17261C` mit 40 % | `#000000` mit 60 % | Abdunklung hinter Sheets |

Kontraste (WCAG, nachgerechnet, hell / dunkel): `inkSecondary` auf `background` 5,7 / 8,2, auf `surface`
6,2 / 7,4 · `primary` auf `background` 4,9 / 10,1, auf `surface` 5,3 / 9,1 · `onPrimary` auf `primary` 5,3 / 9,4 ·
`onPrimarySoft` auf `primarySoft` 6,4 / 8,4 · `warning` auf `warningSoft` 5,4 / 8,1 · `error` auf `errorSoft`
5,3 / 9,0 · `onError` auf `error` 6,5 / 7,7 · `ink` überall > 13. `primary` als Text auf `primarySoft` erreicht
hell nur 4,49, deshalb dort immer `onPrimarySoft`.

`ColorScheme` aus den Tokens bauen (nicht `fromSeed`): `primary/onPrimary`, `primaryContainer` =
`primarySoft`, `onPrimaryContainer` = `onPrimarySoft`, `secondary` = `warning`, `secondaryContainer` =
`warningSoft`, `surface` = `surface`, `onSurface` = `ink`, `onSurfaceVariant` = `inkSecondary`,
`surfaceContainerLowest…High` = `surface`, `surfaceContainerHighest` = `surfaceRaised`, `outline` = `inkSecondary`,
`outlineVariant` = `line`, `error/onError/errorContainer` = `error/onError/errorSoft`, `surfaceTint` transparent.

### 1.2 Hell/Dunkel

`MaterialApp(theme: FoodLogTheme.light(), darkTheme: FoodLogTheme.dark(), themeMode: …)`, Standard
`ThemeMode.system`, in Einstellungen „System / Hell / Dunkel“ (3.8). Wert lokal speichern (`appearance` =
`system|light|dark`), vor dem ersten Frame laden, Teil des Backups. Statusleiste über
`AppBarTheme.systemOverlayStyle`. Im Dunkelmodus keine Kartenschatten.

### 1.3 Schrift: Nunito (als Asset)

Wie in der Schwester-App (Wiedererkennung, runde freundliche Form). `Nunito-Regular/SemiBold/Bold/ExtraBold.ttf`
+ `OFL.txt` nach `assets/fonts/nunito/`, Familie `Nunito` (400/600/700/800) in `pubspec.yaml`, **nicht**
`google_fonts` (lädt aus dem Netz). Lizenz (SIL OFL 1.1) per `LicenseRegistry.addLicense` registrieren.

### 1.4 Typografie-Skala

Größe/Gewicht/Zeilenhöhe, `letterSpacing` überall 0:

| Stil | Wert | Einsatz | Stil | Wert | Einsatz |
|---|---|---|---|---|---|
| `headlineLarge` | 34/800/1.15 | Große Titel | `bodyLarge` | 17/400/1.35 | Fließtext, Eingaben, Schritte |
| `headlineMedium` | 28/800/1.15 | Rezepttitel | `bodyMedium` | 15/400/1.35 | Untertitel, Erklärtexte |
| `headlineSmall` | 22/800/1.2 | Leere Zustände, Sheets, Dialoge (20) | `bodySmall` | 13/400/1.3 | Fußzeilen, Hinweise |
| `titleLarge` | 17/700/1.25 | Navigationsleiste | `labelLarge` | 17/700/1.2 | Buttons |
| `titleMedium` | 17/700/1.25 | Zeilentitel | `labelMedium` | 14/600/1.25 | Mengen, Metazeilen |
| `titleSmall` | 15/800/1.25 | Abschnitte, Zwischenüberschriften | `labelSmall` | 12/800/1.2 | Badges; Tabs 11 |

Kochmodus-Schritt 28/600/1.3. Dynamic Type nicht begrenzen, außer Navigationsleiste (max. 1,3) und
Tab-Leiste (max. 1,2), wie in den Bausteinen der Schwester-App.

### 1.5 Abstände, Radien, Schatten

- 4er-Raster: 4, 8, 12, 16, 20, 24, 32. Seitenrand 16, Abschnittstitel 22 vom Rand, zwischen Abschnitten 24.
- Radien `FoodLogRadius`: `s` 10 (Icon-Kacheln, Mini-Bilder 44), `m` 20 (Karten, Gruppen, Kopfbild),
  `thumb` 14 (Rezeptbilder 56 in Listen), `l` 28 (Dialoge, Sheets oben), `pill` 999 (Buttons, Chips,
  Suchfeld, Tab-Leiste, Badges).
- `shadowCard` hell `BoxShadow(0x1217261C, blur 10, y 2)`, dunkel keiner. `shadowFloating` hell
  `BoxShadow(0x1A000000, blur 16, y 2)`, dunkel `BoxShadow(0x80000000, blur 16, y 2)`. Keine `elevation`.
- Tap-Flächen mindestens 44 × 44.

### 1.6 Icons

Material, abgerundete Variante (`Icons.*_rounded`), 24 (in Zeilen 20), Farbe `primary` oder `inkSecondary`, keine Emojis.
Tabs: Heute `today_rounded`, Rezepte `menu_book_rounded`, Vorrat `kitchen_rounded`, Einkauf
`shopping_cart_rounded`, Mehr `more_horiz_rounded`. Weitere: Hinzufügen `add_rounded`, Suche/leeren
`search_rounded`/`cancel_rounded`, Ordner `folder_rounded`/`create_new_folder_rounded`, Grundvorrat
`push_pin_rounded`, Wochenplan `calendar_month_rounded`, Kochmodus `play_arrow_rounded`, Timer `timer_rounded`,
Gekocht `check_rounded`, Abhaken `radio_button_unchecked_rounded`/`check_circle_rounded`, Mikrofon
`mic_none_rounded`/`mic_rounded`, Zeit `schedule_rounded`, Backup `inventory_2_rounded`, Einstellungen
`settings_rounded`, Löschen `delete_outline_rounded`, Mehr-Menü `more_horiz_rounded`.

## 2. Komponenten

Unter `lib/widgets/`, gleiche Namen und gleiches Verhalten wie in der Schwester-App:
`floating_tab_bar.dart`, `large_title_scaffold.dart`, `nav_bar.dart` (`ClampedAppBar`, `NavTextAction`,
`LargeTitleText`), `surface_group.dart` (`GroupSectionTitle`, `SurfaceGroup`, `IconTile`, `GroupRow`,
`ListChevron`), `empty_state.dart` (`EmptyState`, `LoadErrorState`), `buttons.dart`
(`destructiveButtonStyle`, `tonalButtonStyle`). Neu: `status_badge.dart`, `editor_sheet.dart`.

### 2.1 Tab-Leiste und Navigation

- `HomePage`: `Scaffold(extendBody: true, body: IndexedStack(...), bottomNavigationBar: FloatingTabBar(...))`.
  `IndexedStack` erhält Scrollposition und Eingaben je Tab. Erneutes Tippen auf den aktiven Tab scrollt nach oben.
- 5 Ziele gleich breit: **Heute · Rezepte · Vorrat · Einkauf · Mehr**. Höhe 64, Rand 12, unten
  `max(safeArea.bottom − 12, 12)`, `surface`, `pill`, `shadowFloating`. Aktiv `primary` + Label 800, inaktiv
  `inkSecondary` + 600, keine Hervorhebungs-Pille. Semantics „Vorrat, Tab 3 von 5“. Querverweise
  (z. B. „Alle im Vorrat anzeigen“) wechseln den Tab, statt ihn als Seite zu öffnen.
- Unterseiten per `MaterialPageRoute` (Tab-Leiste dann verdeckt), Kochmodus mit `fullscreenDialog: true`.
- Unten Innenabstand `tabContentBottomPadding`; SnackBars schweben (`SnackBarBehavior.floating`, Radius 16;
  hell `ink`/`background`, Aktion `#9FE3B8`; dunkel `#E5EEE7`/`#0F1612`, Aktion `#1E7A47`).

### 2.2 Große Titel, Navigationsleiste, Suche

- Tab-Wurzeln: `LargeTitleScaffold` (34/800 links, Einzug 20; eingeklappt 17/700 zentriert, Linie `line`).
- Unterseiten: `ClampedAppBar`, Titel zentriert, Zurück und Icons `primary`, Text-Aktionen `NavTextAction`.
- Runder Hinzufügen-Button rechts: Kreis 36 `primary`, `add_rounded` 20 `onPrimary`, Tap-Fläche 44.
- Suchfeld: Höhe 44, `pill`, `surface`, `shadowCard`, Rand 16/12/16/4, `search_rounded` 18, Platzhalter
  `inkSecondary`, `cancel_rounded` nur mit Text. Scrollt mit dem Inhalt.

### 2.3 Gruppen und Zeilen

- `SurfaceGroup`: Karte `surface`, Radius 20, `shadowCard`, Rand 16, Trennlinie `line` (Einzug 60 mit
  Icon-Kachel, sonst 16). `GroupSectionTitle` 15/800 `inkSecondary`, 22/24/22/8.
- `GroupRow`: Mindesthöhe 60, Innenabstand 12/16, Anfang = `IconTile` (32, `primarySoft`/`primary`) bzw.
  Bild, Titel `titleMedium`, Untertitel `bodyMedium` `inkSecondary`, Chevron 20 `inkSecondary` 50 %.
- **Rezeptzeile:** Bild 56 (`thumb` 14; ohne Bild `primarySoft` mit `menu_book_rounded` 24 `onPrimarySoft`),
  Titel max. 2 Zeilen, Metazeile `labelMedium` „30 Min. · 4 Portionen“, Favorit als `favorite_rounded` 14.
- **Fußzeile:** `bodySmall` `inkSecondary`, Einzug 22, 8 oben. **Link-Zeile** am Gruppenende („Alle
  anzeigen“): 15/700 `primary`, Chevron, Höhe 48.

### 2.4 Buttons

| Art | Gestaltung | Einsatz |
|---|---|---|
| Primär | `FilledButton`, Höhe 50, `pill`, `primary`/`onPrimary`, `labelLarge` | Hauptaktion: „Kochmodus starten“, leere Zustände, „Zutaten der Woche …“ |
| Tonal | `tonalButtonStyle`: Höhe 44, `primarySoft`/`onPrimarySoft`, 15/700 | Nebenaktionen („Kochmodus starten“ auf Heute, „Timer 10:00“, „Zurück“ im Kochmodus) |
| Text | `TextButton` `primary` 17/600 | „Abbrechen“, „Gekocht“, „Ausblenden“ |
| Destruktiv | `destructiveButtonStyle`: `error`/`onError` | „Löschen“, „Verwerfen“, „Ersetzen“, „Alle löschen“ |

Kein `OutlinedButton`. Haptik: `selectionClick` beim Abhaken, `lightImpact` beim Speichern.

### 2.5 Dialoge, Sheets, Menüs, Wischen

- Dialog: `surfaceRaised`, Radius 28, Titel 20/800, Text `bodyLarge` `inkSecondary`, rechts „Abbrechen“ +
  Bestätigung (primär oder destruktiv). Löschaktionen sind immer rot.
- **Editor-Sheet** (`editor_sheet.dart`): `showModalBottomSheet(isScrollControlled: true,
  useSafeArea: true)`, volle Höhe, Radius oben 28, Griff 36 × 5 `line`. Kopf: links „Abbrechen“, Mitte Titel
  17/700, rechts „Speichern“ (700, deaktiviert solange Pflichtfelder fehlen; beim Speichern Spinner 18).
  Bei Änderungen fragen „Abbrechen“ und Herunterziehen nach: Dialog **„Änderungen verwerfen?“**, Buttons
  „Weiter bearbeiten“ / „Verwerfen“ (destruktiv). Ohne Änderungen schließt das Sheet sofort.
- Auswahl-Sheets (Aktionen, Abteilung, Verschieben): `surfaceRaised`, Titel `headlineSmall`, Zeilen 56,
  gewählte Option mit `check_rounded` `primary`. Destruktive Aktion zuletzt, Text + Icon `error`.
- Langes Drücken auf Zeilen öffnet das Aktions-Sheet (auf Detailseiten: `more_horiz_rounded`-Menü).
- **Wischen zum Löschen** (`Dismissible`, von rechts): Fläche `error`, `delete_outline_rounded` + „Löschen“
  in `onError`. Ohne Rückfrage; SnackBar „„Milch“ gelöscht“ mit „Rückgängig“ (4 s).
- Fehlermeldungen ohne rohen Fehlertext (intern `debugPrint`). Muster: „<Was> konnte nicht gespeichert
  werden. Bitte versuche es noch einmal.“ Bei Formularen zusätzlich: „Deine Eingaben sind noch da.“

### 2.6 Eingabefelder, Datum, Mengen

- Felder in Gruppen-Karten ohne Rahmen (`InputBorder.none`), Trennlinie `line` Einzug 16, Floating Label
  13/700 `inkSecondary` (Fokus `primary`, Fehler `error`), Eingabe `bodyLarge`, Cursor `primary`.
- Datum: Zeile mit Wert rechts, Tippen öffnet `showDatePicker` (Locale `de`), darüber Chips „+3 Tage“,
  „+1 Woche“, „+1 Monat“. Menge: Zahlenfeld (Komma) + Einheit als Auswahlzeile.
- Chips (`ChoiceChip`): `pill`, Höhe 36, sonst `background` + Rand `line`, gewählt `primary`/`onPrimary`.
  `Switch` in `primary`; `SegmentedButton` `pill`, gewählt `primarySoft`/`onPrimarySoft`.

### 2.7 Leere Zustände

`EmptyState`: Kreis 120 `primarySoft` mit Icon 56 `primary`, 24 Abstand, Titel `headlineSmall`, Text
`bodyLarge` `inkSecondary` (max. Breite 320, höchstens 2 Sätze), darunter optional Primär-Button.
Keine Treffer: `search_rounded` 48 `inkSecondary` 40 %, „Keine Treffer für „…“.“ Ladefehler: `LoadErrorState`.

## 3. Screens

### 3.1 Heute

Großer Titel „Heute“, darunter „Mittwoch, 10. Dezember“ (`bodyMedium` `inkSecondary`, Einzug 20), rechts
`calendar_month_rounded` („Wochenplan“) → 3.2. Abschnitte in dieser Reihenfolge:

1. **Erste Schritte** (eigene Karte, `primarySoft`-Kopfzeile mit Titel „Erste Schritte“ und „2 von 3“):
   drei Zeilen mit Haken (`radio_button_unchecked_rounded` / `check_circle_rounded` `primary`):
   „Erstes Rezept anlegen“, „Vorrat erfassen“, „Etwas auf die Einkaufsliste setzen“. Tippen auf eine offene
   Zeile öffnet den passenden Editor. Fußzeile Text-Button „Ausblenden“ (ohne Rückfrage, dauerhaft). Sind
   alle erledigt, zeigt die Karte einmal „Alles bereit. Viel Freude beim Kochen!“ und fehlt ab dem nächsten Öffnen.
2. **Heute geplant:** Gruppe mit Zeilen **Mittag** und **Abend**. Zeile: Mini-Bild 44 (`s`), oben Tageszeit
   `labelMedium` `inkSecondary`, darunter Titel `titleMedium`, rechts „4 Port.“. Tippen → Rezeptdetail mit
   geplanten Portionen. Unter einer Rezeptzeile (noch nicht gekocht) eine Aktionszeile, Einzug 72:
   Tonal-Button „Kochmodus starten“ (`play_arrow_rounded`) und Text-Button „Gekocht“ (→ Vorratsabzug 3.2).
   Freitext (Variante A): Titel kursiv, kein Bild, keine Aktionszeile und kein Chevron; „Gekocht“ steht als
   Text-Button rechts in der Zeile (VoiceOver „Nudelsalat gekocht“). Ab großer Schrift (`useStackedLayout`)
   stattdessen Aktionszeile, Einzug 72, mit Tonal-Button „Gekocht“ (`check_rounded`). Gekocht: `check_circle_rounded` statt Bild, Titel
   `inkSecondary`, Untertitel „Gekocht“, keine Aktionszeile. Leer: „Noch nichts geplant“ `inkSecondary`,
   rechts `add_rounded` (Label „Mittag heute planen“) → Sheet „Rezept wählen“ für heute.
   Letzte Zeile der Gruppe: `calendar_month_rounded` „Wochenplan“, Untertitel „5 von 14 Mahlzeiten geplant“ → 3.2.
3. **Läuft bald ab:** bis 5 Vorratszeilen (Darstellung 3.5), Reihenfolge wie `ShelfLife.expiringSoon`.
   Link-Zeile „Alle im Vorrat anzeigen“ → Tab Vorrat. Leer: Abschnitt ausblenden.
4. **Was kann ich heute kochen?** bis 3 Rezeptzeilen, Metazeile „Alles da“ (`primary`) bzw. „Fehlt: Sahne“.
   Link-Zeile „Alle anzeigen“ → Unterseite „Was kann ich kochen?“ mit Abschnitten „Alles da“ und
   „Fast alles da“ (bis 2 fehlende Zutaten), je Zeile Tonal-Button „Fehlendes auf die Einkaufsliste“.
   Leer: Fußzeile „Mit deinem Vorrat passt gerade kein Rezept.“
5. **Einkaufsliste:** Zeile `shopping_cart_rounded` „12 Artikel offen“, Untertitel die ersten 3 Namen
   („Milch, Eier, Butter …“) → Tab Einkauf. Leer: „Die Einkaufsliste ist leer.“

### 3.2 Essensplan (Unterseite)

**Entscheidung: eigene Unterseite, kein Abschnitt in „Heute“.** Die Woche hat 14 Plätze, eigenes Blättern
und Wochenzutaten; als Abschnitt würde sie „Läuft bald ab“ und „Was kann ich kochen?“ weit nach unten
schieben, und Wischen zum Blättern kollidiert mit dem Scrollen. „Heute“ zeigt den Tag, die Woche ist einen
Tipp entfernt (Leisten-Icon und Zeile „Wochenplan“).

- Titel „Essensplan“, rechts `NavTextAction` „Heute“ (deaktiviert, wenn die aktuelle Woche sichtbar ist).
- **Wochenleiste** fixiert unter der Leiste: `chevron_left_rounded` (Label „Vorherige Woche“), Mitte
  „KW 50 · 7.–13. Dez.“ (`titleMedium`), `chevron_right_rounded` („Nächste Woche“). Horizontales Wischen blättert.
- **Je Tag Mo–So** ein `GroupSectionTitle` „Montag, 7. Dez.“; heute in `primary` mit Badge „Heute“
  (`primarySoft`/`onPrimarySoft`, `pill`). Darunter Gruppe mit genau zwei Zeilen **Mittag** / **Abend**:
  - leer: „Mittag“ `inkSecondary`, rechts `add_rounded` `primary` (Label „Mittag am Montag planen“) →
    Aktions-Sheet „Rezept wählen“ / „Freitext eingeben“.
  - Rezept: Mini-Bild 44, Tageszeit klein über Titel, rechts „4 Port.“. Tippen → Rezeptdetail.
  - Freitext kursiv ohne Bild; gekocht: `check_circle_rounded` `primary`, Titel `inkSecondary`.
- Aktionen (langes Drücken): „Rezept öffnen“, „Gekocht“, „Portionen ändern“, „Verschieben …“, „Löschen“
  (rot). Wischen löscht mit Rückgängig.
- **Rezept wählen** (Editor-Sheet): Suchfeld mit Fokus, Rezeptzeilen; nach Auswahl Zeile „Portionen“ mit
  Stepper (Start = „Ergibt“), rechts „Speichern“. **Freitext** (Dialog): Feld, Chips „Reste“, „Auswärts“, „Bestellt“.
- **Verschieben** (Sheet): Tage dieser und der nächsten Woche als Liste, je Tag Chips „Mittag“/„Abend“.
  Ziel belegt → Dialog „Platz ist schon belegt“ mit „Tauschen“, „Ersetzen“ (rot), „Abbrechen“.
- **Zutaten der Woche:** am Seitenende Primär-Button „Zutaten der Woche auf die Einkaufsliste“ (deaktiviert
  ohne Rezepte) → Editor-Sheet „Zutaten der Woche“: zusammengefasste Zutaten nach Abteilung, jede Zeile mit
  Haken (an). Vorab abgewählt mit Untertitel: „Im Vorrat: 500 g“, „Immer im Haus“, „Steht schon drauf“.
  Rechts „Hinzufügen (12)“. Danach SnackBar „12 Artikel hinzugefügt“.
- **Gekocht → Vorratsabzug** (Editor-Sheet „Aus dem Vorrat abziehen“): je Zutat Haken, „Mehl −250 g“,
  Untertitel „Danach: 750 g“; nicht geführte Zutaten im Abschnitt „Nicht im Vorrat“ ohne Haken. Fällt ein
  Grundvorrat-Artikel auf 0: Untertitel „Kommt auf die Einkaufsliste“ (`warning`). Rechts „Abziehen“; danach
  als gekocht markieren. Vorrat mit überschrittenem Verbrauchsdatum wird nicht angeboten.
- Leere Woche: Zeilen bleiben sichtbar; einmalig Fußzeile „Tippe auf +, um ein Gericht zu planen.“

### 3.3 Rezepte

- Großer Titel „Rezepte“, runder Hinzufügen-Button („Neues Rezept“), Suchfeld „Rezepte oder Zutaten suchen“.
- Abschnitt „Ordner“: „Alle Rezepte“ (Anzahl rechts), „Favoriten“, Ordner alphabetisch (`folder_rounded`,
  Anzahl), letzte Zeile „Neuer Ordner“ (`create_new_folder_rounded`) → Dialog mit Feld, „Abbrechen“/„Anlegen“.
- Abschnitt „Zuletzt geändert“: 5 Rezeptzeilen. Bei Suche: nur Trefferliste (Titel und Zutaten).
- **Ordnerseite** (eigene Seite mit `LargeTitleScaffold`, Titel = Ordnername): Unterordner, dann Rezeptzeilen.
  Leer: `folder_rounded`, „Noch keine Rezepte in diesem Ordner“, „Lege ein Rezept an oder verschiebe eins hierher.“
- Ein Rezept kann in mehreren Ordnern liegen und erscheint auf jeder dieser Ordnerseiten.
- Rezept-Aktionen: „Kochmodus“, „Zum Plan hinzufügen“, „Ordner …“, „Löschen“ (rot). Wischen löscht.
  „Ordner …“ öffnet ein Sheet „Ordner“ mit Mehrfachauswahl (Haken `check_rounded` `primary` rechts, Tippen
  schaltet um) und Primär-Button „Fertig“; Wegwischen ändert nichts.
- Leer: `menu_book_rounded`, „Noch keine Rezepte“, „Sammle deine Lieblingsgerichte an einem Ort.“, „Rezept anlegen“.

### 3.4 Rezeptdetail und Rezepteditor

**Detail** (eigene Seite): Leiste mit Zurück, `NavTextAction` „Bearbeiten“ und Mehr-Menü („Zum Plan
hinzufügen“, „Ordner …“, „Gekocht“, Trenner, „Rezept löschen“ rot).
- Kopfbild 4:3, Rand 16, Radius 20 (nur wenn vorhanden). Titel `headlineMedium`, Metazeile
  `labelMedium` `inkSecondary`: `schedule_rounded` „30 Min.“ · Ordnernamen (mehrere mit Komma).
- **„Ergibt“:** Gruppe mit Zeile „Ergibt“, Wert mit Einheit („4 Portionen“, „12 Stück“, „1 Kuchen“), rechts
  zwei Kreise 36 `primarySoft` mit `remove_rounded`/`add_rounded` (Tap 44). Bei Abweichung Fußzeile
  „Mengen umgerechnet“ + Text-Button „Zurücksetzen“.
- **Zutaten:** je Zwischenüberschrift ein `GroupSectionTitle` (ohne: „Zutaten“) und eine Gruppe. Zeile: Menge
  in fester Spalte (30 %, `titleMedium`), Name `bodyLarge`, rechts Vorratsstatus: `check_circle_rounded`
  `primary` „vorrätig“, `error_outline_rounded` `warning` „zu wenig“, `radio_button_unchecked_rounded`
  `inkSecondary` „fehlt“, `help_outline_rounded` `inkSecondary` „bitte prüfen“ (Text als Semantics).
  Darunter Link-Zeile „Fehlendes auf die Einkaufsliste“ → Vorschau-Sheet wie Wochenzutaten.
- **Zubereitung:** nummerierte Schritte in einer Gruppe, Nummer im Kreis 28 `primarySoft`/`onPrimarySoft`
  (800), Text `bodyLarge`, Schrittfoto Radius 14 darunter.
- **Notizen:** Karte `surface`, Innenabstand 16. Unten fixiert über Safe Area: Primär-Button „Kochmodus
  starten“ (`play_arrow_rounded`), Rand 16, dahinter Verlauf `background` 0 → 100 % über 24.

**Editor** (Editor-Sheet „Neues Rezept“ / „Rezept bearbeiten“, Pflicht: Titel):
1. Foto 4:3 (`primarySoft`, `add_a_photo_rounded`, „Foto hinzufügen“) → „Foto aufnehmen“, „Aus Fotos
   wählen“, ggf. „Foto entfernen“ (rot). 2. Titel („z. B. Gemüsecurry“), Ordner (alle zugeordneten, mit
   Komma; Tippen → Mehrfachauswahl wie „Ordner …“), Zubereitungszeit (Min.).
3. „Ergibt“: Zahl + Einheit genau **Portionen / Stück / Kuchen** (`SegmentedButton`).
4. „Zutaten“: je Zeile ein Feld („250 g Mehl“). Darunter Text-Buttons „Zutat hinzufügen“ und
   „Zwischenüberschrift hinzufügen“; Zwischenüberschrift als Zeile 15/800 mit Hinweis „z. B. Für den Teig“.
   Umsortieren per Ziehgriff `drag_handle_rounded` rechts, Löschen per Wischen.
5. „Zubereitung“: mehrzeiliges Feld je Schritt, „Schritt hinzufügen“, Schrittfoto optional. 6. „Notizen“.

### 3.5 Vorrat

- Großer Titel „Vorrat“, runder Hinzufügen-Button („Vorrat hinzufügen“), Suchfeld. Abschnitte (leere
  ausblenden): „Nicht mehr verzehren“, „Bald verbrauchen“, „Vorrat“ (A–Z), „Immer im Haus – aufgebraucht“.
- **Zeile:** Name `titleMedium` (Grundvorrat mit `push_pin_rounded` 14 `inkSecondary` davor), Untertitel
  Menge und Lagerort („500 g · Kühlschrank“), rechts Status-Badge (Abschnitt 4).
- Wischen von links: „Aufgebraucht“ (`primary`). Grundvorrat: Menge 0 und automatisch auf die Einkaufsliste,
  SnackBar „Auf die Einkaufsliste gesetzt“ + „Rückgängig“. Wischen von rechts: Löschen.
- **Vorratseintrag** (Editor-Sheet, Pflicht: Name): Name; Menge + Einheit; `SegmentedButton` „Haltbarkeit“
  **Verbrauchsdatum | MHD | Keins** (Vorschlag aus der Abteilung); Datumszeile; Fußzeile je Auswahl
  (Abschnitt 4); Abteilung; Lagerort; Schalter „Immer im Haus“ mit Fußzeile „Fehlt der Artikel, setzt
  FoodLog ihn auf die Einkaufsliste.“
- Leer: `kitchen_rounded`, „Dein Vorrat ist leer“, „Erfasse, was du zu Hause hast. FoodLog erinnert dich,
  bevor etwas abläuft.“, „Vorrat hinzufügen“.

### 3.6 Einkauf

- Großer Titel „Einkauf“, rechts Mehr-Menü: „Erledigte entfernen“, „Alle Artikel löschen“ (rot, Rückfrage).
- **Eingabe-Karte** oben (Höhe 52, `pill`, `surface`, `shadowCard`): Feld „Artikel hinzufügen“, Eingabetaste
  fügt hinzu und behält den Fokus; „2 l Milch“ → Menge „2 l“, Name „Milch“. Rechts Mikrofon 44.
- **Abschnitte nach Abteilung**, feste Reihenfolge (leere ausblenden): Obst & Gemüse · Brot & Backwaren ·
  Kühlregal · Fleisch & Fisch · Tiefkühl · Vorratsschrank · Gewürze & Backzutaten · Getränke ·
  Drogerie & Haushalt · Sonstiges (`Department`). Unbekanntes → „Sonstiges“.
- **Zeile** (Höhe ≥ 52): links Haken-Kreis 24 in Tap-Fläche 44, Name `bodyLarge`, Menge rechts `labelMedium`
  `inkSecondary`. Abgehakt: `check_circle_rounded` `primary`, Text `inkSecondary` durchgestrichen, nach 1 s
  in den einklappbaren Abschnitt „Erledigt (n)“. Aktionen: „Bearbeiten“, „Abteilung ändern“, „Löschen“.
- „Immer im Haus – fehlt“ (vor „Erledigt“): Grundvorrat mit Menge 0, Tonal-Button „Hinzufügen“. „Erledigte
  entfernen“ → Sheet „In den Vorrat übernehmen“ (frische Abteilungen fragen nach dem Datum) / „Nur entfernen“.
- **Mikrofon:** `mic_none_rounded` (Label „Spracheingabe“), nur sichtbar, wenn Spracherkennung **auf dem Gerät**
  für Deutsch verfügbar ist, sonst ausgeblendet (nicht ausgegraut). Aufnahme: `mic_rounded` weiß auf
  Kreis `error`, Platzhalter „Ich höre zu …“, Live-Text im Feld. Ende per Tippen oder nach 2 s Stille.
  „Milch, Eier und Butter“ wird getrennt und als Chips über dem Feld gezeigt (Tippen entfernt), Button
  „Hinzufügen“ übernimmt alle.
- **Siri-Kurzbefehl** „Zur FoodLog-Einkaufsliste hinzufügen“: Rückfrage „Was soll auf die Einkaufsliste?“, Bestätigung
  „Milch steht auf deiner Einkaufsliste.“, gleiche Trennlogik. Berechtigungstexte: Mikrofon „FoodLog nutzt das
  Mikrofon, damit du Artikel per Sprache auf die Einkaufsliste setzen kannst.“ Spracherkennung „Deine Sprache
  wird nur auf diesem iPhone erkannt und nicht übertragen.“
- Leer: `shopping_cart_rounded`, „Alles erledigt“, „Füge Artikel hinzu – per Tastatur oder Sprache.“

### 3.7 Kochmodus

- Vollbild, `background`, Bildschirm bleibt an (Wake Lock). Fortschritt: Balken 4, `pill`, `primary` auf `line`.
- Kopf: links Text-Button „Fertig“ (ab Schritt 2 Dialog „Kochmodus beenden?“ mit „Weiter kochen“,
  „Gekocht“, „Beenden“), Mitte „Schritt 3 von 8“ (`titleMedium`, Semantics-Überschrift), rechts
  `format_list_bulleted_rounded` „Zutaten“ → halbhohes Sheet mit Zutaten in aktueller Menge, abhakbar
  (nur für diese Sitzung).
- Schritttext 28/600/1.3 `ink`, Rand 24, scrollbar, Mengen im Text 800. Genannte Zutaten darunter als
  `bodyLarge` `inkSecondary`.
- **Timer:** Zeitangaben im Text („10 Minuten“, „1 Std.“) ergeben Tonal-Button „Timer 10:00“
  (`timer_rounded`). Laufende Timer als Pillen unter dem Fortschritt (`primarySoft`/`onPrimarySoft`,
  „Schritt 3 · 07:42“, Tippen = Pause/Weiter, langes Drücken „Timer abbrechen“). Ablauf: Haptik + Ton,
  Pille `error`/`onError` „Zeit um“, VoiceOver-Ansage „Timer Schritt 3 abgelaufen“. Zusätzlich lokale
  Mitteilung „Timer abgelaufen“ / „<Rezept> · Schritt 3“, auch bei gesperrtem Bildschirm. Erlaubnis erst
  beim **ersten Timer-Start** erfragen, nie beim App-Start; ohne Erlaubnis läuft der Timer nur in der App.
- Unten zwei Buttons Höhe 56, Abstand 12: „Zurück“ (tonal) und „Weiter“ (primär); im letzten Schritt
  „Fertig gekocht“ → Vorratsabzug (3.2). Wischen wechselt den Schritt. Ab Textgröße > 1,35 Buttons untereinander.
- Ohne Schritte: „Für dieses Rezept sind keine Schritte hinterlegt.“ + „Rezept bearbeiten“.

### 3.8 Mehr, Einstellungen, Backup, Datenschutz

**Mehr** (`LargeTitleScaffold` „Mehr“, `GroupRow` mit `IconTile`):

- **Küche:** Essensplan „Mittag und Abend für die ganze Woche“ (`calendar_month_rounded`) · Immer im Haus
  „Grundvorrat festlegen, der nie ausgehen soll“ (`push_pin_rounded`) · Rezeptordner „Ordner anlegen,
  umbenennen und sortieren“ (`folder_rounded`)
- **Daten:** Backup „Alles inklusive Fotos sichern und wiederherstellen“ (`inventory_2_rounded`)
- **App:** Einstellungen „Darstellung, Timer, Datenschutz“ (`settings_rounded`)

**Immer im Haus:** Liste der Grundvorrat-Artikel mit Menge und Status („vorrätig“ / „fehlt“), Hinzufügen-
Button, Wischen entfernt nur die Markierung (Fußzeile: „Der Artikel bleibt im Vorrat.“).

**Backup** (Unterseite, Karten wie in der Schwester-App):
- „Backup erstellen“: „Sichert Rezepte, Fotos, Vorrat, Einkaufsliste, Essensplan und Einstellungen in einer
  Datei (.foodlog).“ Buttons „Teilen / Sichern“ (primär, Teilen-Menü) und „Speichern unter …“ (tonal).
- „Wiederherstellen“: „Ersetzt alle Daten auf diesem Gerät durch ein Backup. Vorher wird noch einmal
  nachgefragt.“ Dialog „Daten ersetzen?“ mit „Ersetzen“ (rot). Davor automatische Sicherheitskopie.
- Hinweis (`lock_outline_rounded` 18, `bodySmall`): „Backups sind nicht verschlüsselt. Bewahre sie sorgfältig auf.“

**Einstellungen** (Unterseite, Gruppen):
1. „Darstellung“: drei Zeilen „System“, „Hell“, „Dunkel“, gewählte mit `check_rounded` `primary`;
   Fußzeile „Bei „System“ folgt FoodLog der Einstellung deines iPhones.“
2. „Kochtimer“: `notifications_rounded` „Mitteilungen“, Untertitel „Werden beim ersten Timer erfragt“ /
   „Erlaubt“ / „Aus – in den iPhone-Einstellungen änderbar“ (dann öffnet Tippen die iOS-Einstellungen der App).
   „Siri & Kurzbefehle“: `add_shopping_cart_rounded` „„Zur FoodLog-Einkaufsliste hinzufügen““ (Untertitel
   „Auch: „FoodLog-Einkaufsliste ergänzen““) und `shopping_cart_rounded` „„FoodLog-Einkaufsliste öffnen““.
3. „Datenschutz“: `lock_rounded` „Alle Daten bleiben auf diesem Gerät“, `inventory_2_rounded` „Regelmäßig
   sichern“ (→ Backup), `privacy_tip_rounded` „Datenschutzerklärung“ (→ Seite).
   Fußzeile: „FoodLog speichert Rezepte, Fotos, Vorrat, Einkaufsliste und Essensplan ausschließlich auf
   diesem iPhone. Es gibt kein Konto, keine Cloud, keine Werbung und kein Tracking. Spracheingaben werden
   nur auf dem Gerät erkannt.\n\nDa keine Cloud-Kopie existiert, gehen die Daten beim Löschen der App oder
   Verlust des Geräts verloren. Erstelle deshalb regelmäßig ein Backup unter Mehr → Backup.“
4. „Hinweis“: Fußzeile „Die Angaben zur Haltbarkeit ersetzen nicht die eigene Prüfung der Lebensmittel.“
5. „Über FoodLog“: `info_rounded` „Version“ („1.0.0 (1)“), `description_rounded` „Lizenzen“
   (`showLicensePage`), `mail_rounded` „E-Mail schreiben“ mit Untertitel `support@ramorift.com` (VoiceOver
   „E-Mail an support@ramorift.com schreiben“); Tippen öffnet über `url_launcher` eine neue Mail
   (`mailto:support@ramorift.com?subject=FoodLog`, Betreff URL-kodiert). Das öffnet nur die Mail-App, FoodLog
   selbst sendet nichts. Geht das nicht (kein Mail-Konto), wird die Adresse kopiert (SnackBar „Adresse kopiert“).

**LegalInfo** (`lib/app/legal_info.dart`): nur `static const String email = 'support@ramorift.com';`. Kein Name,
keine Anschrift. **Datenschutzerklärung** (`lib/app/privacy_policy.dart`, `PrivacySection`-Liste wie in der
Schwester-App, Seite `privacy_policy_page.dart`): Text wortgleich mit `AppStore/Datenschutzerklaerung.md`;
letzter Abschnitt „Kontakt“ mit `LegalInfo.email`.

## 4. Haltbarkeit und Statusfarben

Verbrauchsdatum ist **streng** (rot, nach Ablauf nicht mehr essen, zählt nicht als vorrätig), MHD ist
**mild** (orange, „prüfen“). Die Kurzform „Verbr.“ bzw. „MHD“ steht immer im Badge, damit der Unterschied
ohne Farbe erkennbar ist. Badge (`status_badge.dart`): `labelSmall`, Innenabstand 3/8, `pill`.

| Zustand (`ExpiryLevel`) | Badge-Text | Farben | Zusatz |
|---|---|---|---|
| `useByExpired` | „Nicht mehr verzehren“ | `onError` auf `error` gefüllt, Icon `dangerous_rounded` 14 | Zeile `errorSoft` hinterlegt |
| `useBySoon` | „Heute verbrauchen“ / „Morgen verbrauchen“ / „Verbr. bis Fr.“ | `error` auf `errorSoft` | – |
| `bestBeforeExpired` | „MHD abgelaufen“ | `warning` auf `warningSoft` | Untertitel „Oft noch gut – prüfen“ |
| `bestBeforeSoon` | „MHD Fr.“ / „MHD heute“ | `warning` auf `warningSoft` | – |
| `ok` | „MHD 12.01.“ / „Verbr. 12.01.“ | `inkSecondary`, ohne Fläche | – (`none`: kein Badge) |

Fußzeilen im Vorratseintrag: Verbrauchsdatum „Für leicht verderbliche Lebensmittel wie Hackfleisch oder
Fisch. Nach Ablauf nicht mehr essen.“ – MHD „Nach Ablauf oft noch genießbar. Aussehen, Geruch und
Geschmack prüfen.“ Grenzen: Verbrauchsdatum ≤ 2 Tage, MHD ≤ 3 Tage (`ShelfLife`).

Dialogtexte: „Rezept löschen?“ – „Geplante Mahlzeiten bleiben mit dem Namen erhalten.“ · „Ordner löschen?“ – „Die
Rezepte bleiben erhalten.“ · „Alle Artikel löschen?“ – Button „Alle löschen“ · Speichern fehlgeschlagen:
SnackBar „Das konnte nicht gespeichert werden. Bitte versuche es noch einmal.“

## 5. App-Icon

Es bleibt das bestehende App-Icon (Schneidebrett aus Holz mit Besteck und Kräutern).
Quelle: `assets/icon/foodlog_icon.png` (1024 × 1024, RGB ohne Alphakanal).

- iOS: `ios/Runner/Assets.xcassets/AppIcon.appiconset` enthält nur iPhone-Größen und den 1024er-Eintrag;
  keine dunkle oder getönte Variante.
- Android: `mipmap-*/ic_launcher.png` aus derselben Quelle.
- Neu erzeugen mit `dart run flutter_launcher_icons` (Einstellungen in `flutter_launcher_icons.yaml`);
  danach iPad-Einträge aus dem Asset-Katalog entfernen, da die App nur für das iPhone erscheint.

## 6. Startbildschirm

Kein Logo, kein Text, nur die Hintergrundfarbe des ersten Screens: Farb-Asset `LaunchBackground` („Any“
`#F3F6EF`, „Dark“ `#0F1612`) in `LaunchScreen.storyboard`, `LaunchImage` entfernen.

## 7. Barrierefreiheit (Prüfliste)

- Kontraste wie in 1.1. Status nie nur über Farbe (Badge-Text, Icon-Form, Semantics).
- Dynamic Type bis 310 % ohne Abschneiden; Titel dürfen umbrechen. Ab Faktor > 1,35 stehen Zeilen mit
  rechtem Zusatz (Menge, Badge, Portionen) untereinander, Aktionszeilen und Kochmodus-Buttons ebenfalls.
- Tap-Flächen ≥ 44 × 44 (auch Haken, Stepper, Mikrofon). „Bewegung reduzieren“
  (`MediaQuery.disableAnimations`): Wischen und Abhaken nur überblenden.
- VoiceOver: Deko `ExcludeSemantics`; Wisch-/Halteaktionen auch als `customSemanticsActions`. Beispiele: „Milch, 2 Liter, nicht erledigt“ (Hinweis „Doppeltippen zum
  Abhaken“) · „Hackfleisch, 500 Gramm, Verbrauchsdatum überschritten, nicht mehr verzehren“ · „Montag,
  Mittag, Gemüsecurry, 4 Portionen“ bzw. „Montag, Mittag, nicht geplant“ · Stepper „Ergibt, 4 Portionen“
  (adjustable, „Erhöhen“/„Verringern“) · Kochmodus: Schrittwechsel kündigt den neuen Text an.

## 8. Abnahme

Prüfung in Hell und Dunkel, mit normaler und größter Schrift: Heute (neu und gefüllt), Essensplan mit allen
Sheets, Rezepte/Ordner/Detail/Editor, Vorrat mit allen Badges, Einkauf mit Mikrofon, Kochmodus mit Timern,
Mehr/Einstellungen/Backup/Datenschutzerklärung, App-Icon (hell, dunkel, getönt), Startbildschirm.
