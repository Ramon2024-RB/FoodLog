# FoodLog – Designvorgaben „Holzbrett“

Verbindliche Umsetzungsvorgaben für Version 1.0; sie ersetzen die frühere Cupertino-Vorgabe und die frühere
grüne Gestaltung „Frische Küche“ vollständig.
Aufbau und Bausteine folgen den anderen Apps desselben Anbieters (Material-Basis mit eigenen Tokens, große
Titel, gruppierte Karten, schwebende Tab-Leiste, im Folgenden „Schwester-App“). Eigene Identität: warm und
einladend wie eine Küche am Abend. Die Farben kommen aus dem App-Icon: cremige Arbeitsfläche, Akzent in Zimt
bzw. Karamell wie das Holzbrett, Kräutergrün nur dort, wo etwas frisch, vorrätig oder erledigt ist.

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
| `background` | `#F7F1E8` | `#1A1411` | Seitenhintergrund |
| `surface` | `#FFFCF7` | `#261E19` | Karten, Gruppen, Zeilen, Tab-Leiste |
| `surfaceRaised` | `#FFFFFF` | `#30261F` | Dialoge, Bottom Sheets, Menüs |
| `ink` | `#2B1F17` | `#F5ECE3` | Haupttext |
| `inkSecondary` | `#6E5B4D` | `#BFAE9F` | Nebentext, Mengen, inaktive Tabs, Platzhalter, Nebenaktionen |
| `primary` (Zimt / Karamell) | `#9C4A17` | `#F0A46B` | Akzent, aktive Tabs, Buttons, Links, Fortschritt |
| `onPrimary` | `#FFFFFF` | `#3A1A06` | Text/Icons auf `primary` |
| `primarySoft` | `#F6E3D3` | `#4A2E1C` | Icon-Kacheln, Chips, Badge „Heute“, Kreise, Hero-Karte |
| `onPrimarySoft` | `#7A3810` | `#FFD2AE` | Text/Icons auf `primarySoft` |
| `herb` (Kräutergrün) | `#2A6E38` | `#8FD49B` | Erfolg: Haken „erledigt“/„abgehakt“, „vorrätig“, „Alles da“, „Gekocht“ |
| `onHerb` | `#FFFFFF` | `#0B2611` | Text/Icons auf gefülltem `herb` (Wischaktion „Aufgebraucht“) |
| `herbSoft` | `#E3F0DC` | `#1F3324` | Hinterlegung zu `herb` (Kachel „erledigt“, Leerkarte Kochvorschläge) |
| `fresh` | `#4FA83D` | `#4FA83D` | Nur Deko, nie Text oder Bedienelement |
| `leaf` | `#CDEBC0` | `#8FD49B` | Nur Deko |
| `warning` | `#8C5A00` | `#FFC46B` | MHD-Hinweise (Text und Icon) |
| `warningSoft` | `#FBEBC8` | `#3A2C12` | Hinterlegung MHD-Badge |
| `error` | `#B3261E` | `#FFB4AB` | Verbrauchsdatum, Löschen, Fehler, Aufnahme läuft |
| `onError` | `#FFFFFF` | `#690005` | Text auf gefülltem `error` |
| `errorSoft` | `#FBE1DE` | `#3B1D1A` | Hinterlegung Verbrauchsdatum-Badge und -Zeile |
| `line` | `#E8DDD0` | `#3A2F27` | Trennlinien, Ränder, Fortschritts-Hintergrund |
| `scrim` | `#2B1F17` mit 40 % (`0x662B1F17`) | `#000000` mit 60 % | Abdunklung hinter Sheets |
| `snackBarBackground` / `snackBarText` / `snackBarAction` | `#2B1F17` / `#F7F1E8` / `#FFD2AE` | `#F5ECE3` / `#1A1411` / `#9C4A17` | SnackBar |

Bedeutung der Farben: **Zimt/Karamell (`primary`) = „Hier kannst du etwas tun“** (Buttons, Links, aktive
Tabs). **Kräutergrün (`herb`) = „Das ist erledigt bzw. vorhanden“.** Bernstein (`warning`) = MHD prüfen,
Rot (`error`) = Verbrauchsdatum, Löschen, Fehler. Grün wird nie für Bedienelemente verwendet.

Kontraste (WCAG 2.x, gerundet, hell / dunkel): `ink` auf `background` 14,3 / 15,6, auf `surface` 15,6 / 14,0,
auf `primarySoft` 12,8 / 10,6 · `inkSecondary` auf `background` 5,7 / 8,5, auf `surface` 6,3 / 7,6, auf
`surfaceRaised` 6,4 / 6,9 · `primary` auf `background` 5,5 / 8,9, auf `surface` 6,0 / 8,0 · `onPrimary` auf
`primary` 6,2 / 7,7 · `onPrimarySoft` auf `primarySoft` 7,0 / 8,9 · `herb` auf `surface` 6,1 / 9,4, auf
`herbSoft` 5,2 / 7,8 · `onHerb` auf `herb` 6,2 / 9,3 · `warning` auf `warningSoft` 5,0 / 8,6 · `error` auf
`errorSoft` 5,3 / 9,0 · `onError` auf `error` 6,5 / 7,7 · SnackBar-Aktion auf SnackBar 11,5 / 5,3.
Nicht-Text (≥ 3): `primary` auf `primarySoft` 4,9 / 6,0 (Button und Topf in der Hero-Karte), `herb` auf
`primarySoft` 5,0 / 7,1 (Blatt), `primary` auf `line` 4,6 / 5,9 (Fortschritt). `primary` als **Text** auf
`primarySoft` nicht verwenden, dort immer `onPrimarySoft`. Werte bei der Umsetzung einmal mit einem
Kontrast-Werkzeug gegenprüfen.

`ColorScheme` aus den Tokens bauen (nicht `fromSeed`): `primary/onPrimary`, `primaryContainer` =
`primarySoft`, `onPrimaryContainer` = `onPrimarySoft`, `secondary` = `warning`, `secondaryContainer` =
`warningSoft`, `tertiary` = `herb`, `onTertiary` = `onHerb`, `tertiaryContainer` = `herbSoft`,
`onTertiaryContainer` = `herb`, `surface` = `surface`, `onSurface` = `ink`, `onSurfaceVariant` = `inkSecondary`,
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
- Radien `FoodLogRadius`: `s` 10 (Icon-Kacheln, Mini-Bilder 44), `tile` 12 (Tageszeit-Kacheln 44 auf
  Heute), `m` 20 (Karten, Gruppen, Kopfbild), `thumb` 14 (Rezeptbilder 56 in Listen, Bild 64 in der
  Hero-Karte), `xl` 24 (Hero-Karte und Willkommenskarte auf Heute), `l` 28 (Dialoge, Sheets oben), `pill` 999
  (Buttons, Chips, Suchfeld, Tab-Leiste, Badges).
- `shadowCard` hell `BoxShadow(0x142B1F17, blur 10, y 2)`, dunkel keiner. `shadowFloating` hell
  `BoxShadow(0x1A000000, blur 16, y 2)`, dunkel `BoxShadow(0x80000000, blur 16, y 2)`. Keine `elevation`.
- Tap-Flächen mindestens 44 × 44.

### 1.6 Icons

Material, abgerundete Variante (`Icons.*_rounded`), 24 (in Zeilen 20), keine Emojis. Farbe: frei stehend
`primary` (bedienbar) oder `inkSecondary` (Info); in Kacheln `onPrimarySoft` auf `primarySoft`; Zustand
„erledigt/vorrätig“ `herb`.
Neu auf Heute: Mittag `wb_sunny_rounded`, Abend `dark_mode_rounded`, Gericht ohne Bild `restaurant_rounded`,
Kochvorschläge `eco_rounded`.
Tabs: Heute `today_rounded`, Rezepte `menu_book_rounded`, Vorrat `kitchen_rounded`, Einkauf
`shopping_cart_rounded`, Mehr `more_horiz_rounded`. Weitere: Hinzufügen `add_rounded`, Suche/leeren
`search_rounded`/`cancel_rounded`, Ordner `folder_rounded`/`create_new_folder_rounded`, Grundvorrat
`push_pin_rounded`, Wochenplan `calendar_month_rounded`, Kochmodus `play_arrow_rounded`, Timer `timer_rounded`,
Gekocht `check_rounded`, Abhaken `radio_button_unchecked_rounded`/`check_circle_rounded`, Mikrofon
`mic_none_rounded`/`mic_rounded`, Zeit `schedule_rounded`, Backup `inventory_2_rounded`, Einstellungen
`settings_rounded`, Löschen `delete_outline_rounded`, Mehr-Menü `more_horiz_rounded`, Menge/„Menge ändern“
`scale_rounded` (Waage, passt zu jeder Einheit; nicht `people_rounded`).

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
  `inkSecondary` + 600, keine Hervorhebungs-Pille (Zimt hell bzw. Karamell dunkel). Semantics „Vorrat, Tab 3 von 5“. Querverweise
  (z. B. „Alle im Vorrat anzeigen“) wechseln den Tab, statt ihn als Seite zu öffnen.
- Unterseiten per `MaterialPageRoute` (Tab-Leiste dann verdeckt), Kochmodus mit `fullscreenDialog: true`.
- Unten Innenabstand `tabContentBottomPadding`; SnackBars schweben (`SnackBarBehavior.floating`, Radius 16,
  Farben `snackBarBackground`/`snackBarText`/`snackBarAction` aus 1.1).

### 2.2 Große Titel, Navigationsleiste, Suche

- Tab-Wurzeln: `LargeTitleScaffold` (34/800 links, Einzug 20; eingeklappt 17/700 zentriert, Linie `line`).
- Unterseiten: `ClampedAppBar`, Titel zentriert, Zurück und Icons `primary`, Text-Aktionen `NavTextAction`.
- Runder Hinzufügen-Button rechts: Kreis 36 `primary`, `add_rounded` 20 `onPrimary`, Tap-Fläche 44.
- Suchfeld: Höhe 44, `pill`, `surface`, `shadowCard`, Rand 16/12/16/4, `search_rounded` 18, Platzhalter
  `inkSecondary`, `cancel_rounded` nur mit Text. Scrollt mit dem Inhalt.

### 2.3 Gruppen und Zeilen

- `SurfaceGroup`: Karte `surface`, Radius 20, `shadowCard`, Rand 16, Trennlinie `line` (Einzug 60 mit
  Icon-Kachel, sonst 16). `GroupSectionTitle` 15/800 `inkSecondary`, 22/24/22/8.
- `GroupRow`: Mindesthöhe 60, Innenabstand 12/16, Anfang = `IconTile` (32, Radius 10, `primarySoft` mit Icon
  20 `onPrimarySoft`; Variante `IconTileTone.herb`: `herbSoft`/`herb`; Parameter `size` für 36 und 44) bzw.
  Bild, Titel `titleMedium`, Untertitel `bodyMedium` `inkSecondary`, Chevron 20 `inkSecondary` 50 %.
- **Rezeptzeile:** Bild 56 (`thumb` 14; ohne Bild `primarySoft` mit `menu_book_rounded` 24 `onPrimarySoft`),
  Titel max. 2 Zeilen, Metazeile `labelMedium` „30 Min. · 4 Portionen“, Favorit als `favorite_rounded` 14.
- **Fußzeile:** `bodySmall` `inkSecondary`, Einzug 22, 8 oben. **Link-Zeile** am Gruppenende („Alle
  anzeigen“): 15/700 `primary`, Chevron, Höhe 48.

### 2.4 Buttons

| Art | Gestaltung | Einsatz |
|---|---|---|
| Primär | `FilledButton`, Höhe 50, `pill`, `primary`/`onPrimary`, `labelLarge` | Hauptaktion: „Kochmodus starten“, leere Zustände, „Zutaten der Woche …“ |
| Primär klein | `FilledButton`, Höhe 44, `pill`, `primary`/`onPrimary`, 17/700, Icon 20 | Hero-Karte auf Heute („Gericht planen“, „Kochmodus starten“ …) |
| Tonal | `tonalButtonStyle`: Höhe 44, `primarySoft`/`onPrimarySoft`, 15/700 | Nebenaktionen („Kochmodus starten“ im Essensplan, „Timer 10:00“, „Zurück“ im Kochmodus, „Rezept anlegen“ in Leerkarten) |
| Tonal kompakt | `tonalButtonStyle(compact: true)`: sichtbar Höhe 36, Tap-Fläche 44, Innenabstand 12, Icon 18 + Text 15/700 | „Planen“ in leeren Mahlzeitzeilen auf Heute |
| Text | `TextButton` `primary` 17/600 | „Abbrechen“, „Gekocht“ |
| Text dezent | `TextButton` `inkSecondary` 15/700 | Nebenaktionen, die nicht auffallen sollen: „Ausblenden“ |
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
  Kopf bei großer Schrift: Schrift höchstens 130 %, jede Aktion höchstens 30 % der Breite und
  verkleinert sich (`FittedBox`), der Titel bleibt einzeilig und kürzt sich mit „…“ – nie Überlauf.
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
  `Switch` in `primary`.
- **Segment-Auswahl** (`SegmentedChoice`, `segmented_choice.dart`): für 2–3 kurze Optionen. `pill`, Rand
  `line`, Höhe ≥ 44, Beschriftung `bodyMedium` 700, gewählt `primarySoft`/`onPrimarySoft`. Jedes Segment ist
  so breit wie seine Beschriftung, der Rest wird gleich verteilt. **Beschriftungen brechen nie um** und
  werden nie getrennt: Kurzformen im Segment (z. B. „Verbrauch bis“), Zeilen und Hinweise darunter
  dürfen ausschreiben („Verbrauchsdatum“). Passt die Zeile nicht (große Schrift, schmales Gerät),
  stehen die Optionen untereinander mit Haken `check_rounded`. Mehr als drei Optionen: Chips mit
  Umbruch (wie `YieldUnitPicker`). Kein `SegmentedButton` (gleich breite Segmente trennen lange Wörter).

### 2.6a Tastatur

- Die Tastatur geht so zu, wie man es aus iOS-Apps kennt – app-weit (`keyboard.dart`):
  - **Tippen daneben** schließt sie (`KeyboardDismissal` im App-Builder); Taps auf Buttons und Zeilen
    lösen trotzdem aus.
  - **Ziehen** in Listen, Formularen und Sheets schließt sie (`FoodLogScrollBehavior`,
    `keyboardDismissBehavior: onDrag`; im Editor-Sheet zusätzlich direkt gesetzt).
  - **Eingabetaste:** einzeilige Felder mit Folgefeld „Weiter“ (`GroupTextField.nextFocus`), das letzte
    bzw. einzige Feld „Fertig“ – Tastatur zu bzw. Aktion ausführen (Einkauf: Artikel hinzufügen, Fokus
    bleibt). Mehrzeilige Felder (Zubereitung, Notizen) behalten den Zeilenumbruch.
  - **Vor Auswahl-Sheets, Menüs und Datumswählern** schließt sie (`dismissKeyboard()`); nach dem
    Schließen der Auswahl geht sie nicht wieder auf.
  - **Leiste „Fertig“ über dem Ziffernblock** (`keyboard_done_bar.dart`): Zahlenfelder ohne Eingabetaste
    (Menge, Zubereitungszeit, Ergibt; `TextInputType.number`/Dezimal, Telefon) bekommen sie automatisch über
    `GroupTextField`. Sie liegt im obersten Overlay direkt über der Tastatur (`viewInsets`, auch in
    Bottom-Sheets), nur solange das Feld fokussiert und die Tastatur sichtbar ist. Höhe 44 + Trennlinie
    `line` oben, Fläche `background`, rechts Text-Button **„Fertig“** `primary` 700 (Tap-Fläche ≥ 44,
    Schrift höchstens 130 %), schließt nur die Tastatur – auch wenn es ein Folgefeld gibt. Tippen auf die
    Leiste daneben schließt nicht. Felder halten beim Einblenden 64 pt Abstand frei, damit die Leiste sie
    nicht verdeckt. Einblenden 150 ms, bei „Bewegung reduzieren“ sofort. VoiceOver: Button „Fertig“,
    Hinweis „Tastatur schließen“.
- **Autofokus** nur, wo man sofort tippt und es ein zentrales Feld gibt: neuer Vorrat (Name), neues
  Rezept (Titel), Textdialoge (Neuer Ordner, Freitext im Plan). Kein Autofokus beim Bearbeiten
  (Rezept, Vorrat, Artikel), nicht beim Prüfen eines übernommenen Rezepts, nicht in „Text einfügen“ und
  nicht in Such-/Auswahl-Sheets („Rezept wählen“).

### 2.7 Leere Zustände

`EmptyState`: Kreis 120 `primarySoft` mit Icon 56 `onPrimarySoft`, 24 Abstand, Titel `headlineSmall`, Text
`bodyLarge` `inkSecondary` (max. Breite 320, höchstens 2 Sätze), darunter optional Primär-Button.

`EmptyCard` (neu, `empty_card.dart`, für leere Abschnitte innerhalb einer Seite, z. B. auf Heute): Karte wie
`SurfaceGroup`, Innenabstand 16, Zeile mit `IconTile` 44 (Radius 12) und Text `bodyMedium` `inkSecondary`
(Abstand 12), darunter optional (12 Abstand, Einzug 56) Tonal-Button; alternativ als letzte Zeile eine
`GroupLinkRow`. Ein Abschnitt zeigt nie nur einen grauen Satz ohne Fläche.
Keine Treffer: `search_rounded` 48 `inkSecondary` 40 %, „Keine Treffer für „…“.“ Ladefehler: `LoadErrorState`.

## 3. Screens

### 3.1 Heute

**Kopf:** Großer Titel „Heute“, darunter das Datum „Donnerstag, 11. Dezember“ (`GermanDates.fullDay`,
`bodyMedium` `inkSecondary`, Einzug 20, darf umbrechen). Rechts in der Leiste der Wochenplan-Button: Kreis 36
`primarySoft` mit `calendar_month_rounded` 20 `onPrimarySoft`, Tap-Fläche 44, Tooltip/Label „Wochenplan“ → 3.2.
Datum und Gruß werden beim Aufbau und bei jeder Rückkehr in die App (`AppLifecycleState.resumed`) neu berechnet.

Abschnitte in dieser Reihenfolge:

0. **Kopfkarte** (genau eine): entweder Willkommenskarte (3.1.1) oder Hero-Karte (3.1.2), nie beide.
1. **Heute geplant** (3.1.3)
2. **Läuft bald ab** (3.1.4)
3. **Was kann ich heute kochen?** (3.1.5)
4. **Einkaufsliste** (3.1.6)

#### 3.1.0 Gruß nach Tageszeit

Reine Funktion `Greeting.forTime(DateTime)` in `lib/domain/greeting.dart` (mit Unit-Tests an allen Grenzen):

| Uhrzeit | Gruß |
|---|---|
| 05:00–10:59 | „Guten Morgen“ |
| 11:00–16:59 | „Guten Tag“ |
| 17:00–04:59 | „Guten Abend“ |

Der Gruß steht nur einmal auf dem Screen: als erste Zeile der Kopfkarte (`labelMedium` `onPrimarySoft` in der
Hero-Karte bzw. `inkSecondary` in der Willkommenskarte), nicht in der Datumszeile.

#### Welche Kopfkarte?

| Bedingung | Kopfkarte |
|---|---|
| Erste Schritte nicht ausgeblendet **und** (nicht abgeschlossen **oder** in dieser Sitzung gerade abgeschlossen) | Willkommenskarte |
| sonst (ausgeblendet oder in einer früheren Sitzung abgeschlossen) | Hero-Karte |

Die Bedingung entspricht der bisherigen Anzeige von „Erste Schritte“ (`gettingStartedHidden`,
`gettingStartedCompleted`, „Alles bereit“ einmal pro Sitzung). Wird die Willkommenskarte über „Ausblenden“
geschlossen, erscheint an derselben Stelle sofort die Hero-Karte (Überblendung 250 ms; bei „Bewegung
reduzieren“ ohne Animation). Begründung: Beide Karten fordern zum Loslegen auf. Zwei große Karten übereinander
würden doppelt dasselbe sagen und „Heute geplant“ unter den sichtbaren Bereich schieben.

#### Illustration „Kochtopf“

Eigene Zeichnung, kein Asset, kein Paket: `CookingPotIllustration` (`lib/widgets/cooking_pot_illustration.dart`,
`CustomPainter`, quadratisch, Größe als Parameter, 88 in der Hero-Karte, 64 in der Willkommenskarte). Maße
bezogen auf eine 88er-Zeichenfläche, beim Zeichnen skaliert:

- **Topfkörper:** abgerundetes Rechteck x 16–72, y 40–76, Radien oben 4, unten 16, Farbe `primary`.
- **Rand:** abgerundetes Rechteck x 11–77, y 34–42, Radius 4, Farbe `primary`.
- **Griffe:** links x 5–13 und rechts x 75–83, je y 46–53, Radius 3, Farbe `primary`.
- **Glanz:** abgerundetes Rechteck x 22–27, y 47–68, Radius 3, `onPrimary` mit 25 % Deckkraft.
- **Dampf:** drei senkrechte Wellenlinien bei x 32, 44, 56 von y 28 nach y 8 (je zwei Bögen, Ausschlag ±3),
  Strich 3,5, runde Enden, `primary` mit 55 % Deckkraft.
- **Blatt:** spitz zulaufende Blattform (zwei quadratische Bézierkurven) mit Mittelpunkt (70, 32), Länge 22,
  Breite 11, um −35° gedreht, Farbe `herb`; Mittelrippe als Linie 1,5 in `herbSoft`.
- Statisch, keine Animation. Für VoiceOver ausgeblendet (`ExcludeSemantics`). Farben ausschließlich aus
  `FoodLogColors`, dadurch automatisch hell/dunkel.

#### 3.1.1 Willkommenskarte (ersetzt „Erste Schritte“)

Rand 16 (oben 12), Fläche `surface`, Radius `xl` 24, `shadowCard`, Innenabstand 20.

- **Kopf:** links Spalte mit Gruß (`labelMedium` `inkSecondary`), Titel „Willkommen in deiner Küche“
  (`headlineSmall` 22/800 `ink`, Semantics-Überschrift) und Text „Drei kleine Schritte, dann weiß FoodLog, was du
  kochen kannst.“ (`bodyMedium` `inkSecondary`, 4 Abstand). Rechts (Abstand 12) `CookingPotIllustration` 64.
  Ab Textgröße > 1,35 steht die Illustration über dem Text (linksbündig).
- **Fortschritt** (16 darunter): drei Segmente in einer Zeile, je gleich breit, Höhe 6, `pill`, Abstand 6;
  erledigt `herb`, offen `line`. Rechts (Abstand 12) „1 von 3“ (`labelMedium` `inkSecondary`). Semantics der
  ganzen Zeile: „1 von 3 Schritten erledigt“.
- **Schritte** (12 darunter, Trennlinie `line` mit Einzug 48 zwischen den Zeilen, Mindesthöhe 56):
  `IconTile` 36 + Text `titleMedium` + Chevron. Offen: Kachel `primarySoft` mit `menu_book_rounded` „Erstes
  Rezept anlegen“ (→ Auswahl-Sheet „Rezept hinzufügen“, 3.4a), `kitchen_rounded` „Vorrat erfassen“ (→ Vorratseditor),
  `shopping_cart_rounded` „Etwas auf die Einkaufsliste setzen“ (→ Tab Einkauf). Erledigt: Kachel `herbSoft` mit
  `check_rounded` `herb`, Text `inkSecondary`, Untertitel „Erledigt“, kein Chevron, nicht tippbar. Semantics wie
  bisher (`checked`, offene Schritte als Button).
- **Fuß:** Trennlinie, rechts Text-Button dezent „Ausblenden“ (ohne Rückfrage, dauerhaft).
- **Alles erledigt** (einmal, in der Sitzung des Abschließens): statt Fortschritt und Schritten nur der Kopf mit
  Titel „Alles bereit“ und Text „Viel Freude beim Kochen!“; Fuß unverändert. Ab dem nächsten Öffnen Hero-Karte.

#### 3.1.2 Hero-Karte „Was kochen wir heute?“

Rand 16 (oben 12), Fläche `primarySoft`, Radius `xl` 24, kein Schatten (auch hell), Innenabstand 20. Alle Texte
in `onPrimarySoft`. Aufbau: links eine Textspalte (erste Zeile Gruß `labelMedium`, darunter Titel
`headlineSmall` 22/800, darunter Untertitel `bodyMedium`, 4 Abstand), rechts (Abstand 12) Illustration 88 bzw.
Rezeptbild; darunter (16 Abstand) die Buttons in einer Zeile (Abstand 8, ab Textgröße > 1,35 untereinander und
volle Breite). Ab Textgröße > 1,35 steht auch Illustration/Bild über dem Text.

**Zielmahlzeit:** vor 14:00 Uhr **Mittag**, sofern Mittag noch nicht gekocht ist, sonst **Abend**. Ab 14:00 Uhr
immer **Abend** (ein ungekochtes Mittagessen bleibt dann nur in „Heute geplant“ sichtbar). Reine Funktion
`HeroMeal.select(now, entries)` in `lib/domain/`, mit Unit-Tests (13:59/14:00, Mittag gekocht, Freitext, leer).

| Zustand | Titel | Untertitel | Rechts | Buttons | Tippen auf Karte |
|---|---|---|---|---|---|
| **H1** Zielmahlzeit leer, Rezepte vorhanden | „Was kochen wir heute?“ | „Mittag ist noch frei.“ / „Abend ist noch frei.“ | Kochtopf 88 | Primär klein „Gericht planen“ (`add_rounded`) → Sheet „Rezept wählen“ für heute und die Zielmahlzeit | – |
| **H2** Zielmahlzeit leer, noch keine Rezepte | „Was kochen wir heute?“ | „Leg dein erstes Rezept an, dann kannst du es hier planen.“ | Kochtopf 88 | Primär klein „Rezept anlegen“ (`add_rounded`) → Auswahl-Sheet „Rezept hinzufügen“ (3.4a) | – |
| **H3** Rezept geplant, nicht gekocht | Rezepttitel (max. 2 Zeilen) | „Abend · 4 Portionen“ | Rezeptbild 64 (`thumb` 14); ohne Bild Kochtopf 88 | Primär klein „Kochmodus starten“ (`play_arrow_rounded`) + Text-Button „Gekocht“ (`primary`, → Vorratsabzug 3.2) | Rezeptdetail mit geplanten Portionen; langes Drücken = Aktions-Sheet wie im Essensplan |
| **H4** Freitext geplant, nicht gekocht | Freitext kursiv | „Abend“ | Kochtopf 88 | Primär klein „Gekocht“ (`check_rounded`) | Aktions-Sheet |
| **H5** Zielmahlzeit gekocht (Abend gekocht) | „Für heute ist gekocht.“ | „Lust, schon für morgen zu planen?“ | Kochtopf 88 | Primär klein „Morgen planen“ (`calendar_month_rounded`) → Essensplan (3.2) | – |

Button „Primär klein“: Fläche `primary`, Text/Icon `onPrimary` (siehe 2.4). Semantics: Karte als Gruppe;
Gruß und Titel als eine Überschrift („Guten Abend. Was kochen wir heute?“), H3 zusätzlich „Abend, Gemüsecurry,
4 Portionen“; Buttons einzeln erreichbar; `customSemanticsActions` wie bei Planzeilen.

#### 3.1.3 Heute geplant

`GroupSectionTitle` „Heute geplant“, Gruppe mit Zeilen **Mittag** und **Abend**, Trennlinien-Einzug 72.

- **Leer:** links Kachel 44 (Radius `tile` 12) `primarySoft` mit `wb_sunny_rounded` (Mittag) bzw.
  `dark_mode_rounded` (Abend) 22 `onPrimarySoft`. Oben Tageszeit (`labelMedium` `inkSecondary`), darunter
  „Noch frei“ (`titleMedium` `inkSecondary`). Rechts Tonal kompakt „Planen“ (`add_rounded`, Label „Mittag heute
  planen“) → Sheet „Rezept wählen“ für heute. Ganze Zeile tippbar. VoiceOver „Mittag, nichts geplant“.
- **Rezept:** Mini-Bild 44 (`s`); ohne Bild Kachel 44 `primarySoft` mit `restaurant_rounded` `onPrimarySoft`.
  Oben Tageszeit `labelMedium` `inkSecondary`, darunter Titel `titleMedium`, rechts „4 Port.“. Tippen →
  Rezeptdetail mit geplanten Portionen. Aktionszeile (Einzug 72: Tonal „Kochmodus starten“, Text „Gekocht“)
  **nur, wenn diese Mahlzeit nicht gerade die Zielmahlzeit der Hero-Karte ist** – sonst stünden dieselben Buttons
  doppelt untereinander. Bei sichtbarer Willkommenskarte gibt es keine Hero-Karte, dann haben alle offenen
  Rezeptzeilen ihre Aktionszeile.
- **Freitext:** Titel kursiv, Kachel 44 `primarySoft` mit `restaurant_rounded`, kein Chevron; „Gekocht“ als
  Text-Button rechts (VoiceOver „Nudelsalat gekocht“), ab großer Schrift als Aktionszeile mit Tonal „Gekocht“
  (`check_rounded`). Entfällt ebenfalls, wenn die Mahlzeit Zielmahlzeit der Hero-Karte ist.
- **Gekocht:** Kachel 44 `herbSoft` mit `check_rounded` `herb`, Titel `inkSecondary`, Untertitel „Gekocht“, keine
  Aktionszeile.
- **Letzte Zeile:** `IconTile` 32 `calendar_month_rounded` „Wochenplan“, Untertitel „5 von 14 Mahlzeiten
  geplant“ → 3.2.

#### 3.1.4 Läuft bald ab

Bis 5 Vorratszeilen (Darstellung 3.5), Reihenfolge wie `ShelfLife.expiringSoon`. Link-Zeile „Alle im Vorrat
anzeigen“ → Tab Vorrat. Leer: Abschnitt ausblenden.

#### 3.1.5 Was kann ich heute kochen?

Bis 3 Rezeptzeilen, Metazeile „Alles da“ (`herb`) bzw. „Fehlt: Sahne“ (`inkSecondary`). Link-Zeile „Alle
anzeigen“ → Unterseite „Was kann ich kochen?“ (3.1.5a).

#### 3.1.5a Unterseite „Was kann ich kochen?“

Erreichbar von Heute („Alle anzeigen“, „Was fehlt?“) und vom Tab Rezepte (3.3). Abgleich für „Ergibt“ des
Rezepts (`CookSuggestions` in `lib/domain/cook_suggestions.dart`); Rezepte ohne Zutaten oder mit „bitte prüfen“
fehlen. Drei Abschnitte, je sortiert nach Anzahl fehlender Zutaten, dann Titel:

| Abschnitt | Inhalt | Metazeile | Darstellung |
|---|---|---|---|
| „Alles da“ | nichts fehlt | „Alles da“ (`herb`) | immer offen |
| „Fast alles da“ | 1–2 fehlende Zutaten (`almostLimit`) | „Fehlt: Sahne, Lauch“ (`inkSecondary`) | immer offen |
| „Dafür fehlt mehr (n)“ | mehr als 2 fehlende Zutaten | „4 Zutaten fehlen“ (`inkSecondary`) | ganz unten; eingeklappt, solange es Treffer in den beiden oberen Abschnitten gibt, sonst offen. Rechts im Abschnittstitel `expand_more_rounded`/`expand_less_rounded` (Tooltip „Aufklappen“/„Einklappen“) wie „Erledigt (n)“ im Einkauf |

Jede Zeile mit fehlenden Zutaten hat darunter den Tonal-Button „Fehlendes einkaufen“ (`add_shopping_cart_rounded`,
einzeilig; VoiceOver „Fehlendes auf die Einkaufsliste setzen“) → Vorschau mit Haken. Leer: ohne Vorrat `EmptyState` `kitchen_rounded` „Noch kein Vorrat“ – „Erfasse deinen Vorrat, dann siehst
du hier, was du kochen kannst.“ mit Primär-Button „Zum Vorrat“ (schließt die Unterseite, wechselt zum Tab Vorrat);
mit Vorrat, aber ohne abgleichbares Rezept `soup_kitchen_rounded` „Gerade passt kein Rezept“ – „Lege Rezepte mit
Zutaten an oder prüfe Mengen und Daten in deinem Vorrat.“

Leer immer als `EmptyCard` mit `IconTile` 44 `IconTileTone.herb` (`eco_rounded`):

| Fall | Text | Aktion |
|---|---|---|
| Noch keine Rezepte | „Leg deine Lieblingsrezepte an – dann zeigt dir FoodLog hier, was du mit deinem Vorrat kochen kannst.“ | keine (die Kopfkarte bietet „Rezept anlegen“ bereits an) |
| Rezepte, aber kein Vorrat | „Erfasse deinen Vorrat, dann siehst du hier, was du kochen kannst.“ | Link-Zeile „Zum Vorrat“ → Tab Vorrat; entfällt, solange die Willkommenskarte sichtbar ist |
| Rezepte und Vorrat, kein Treffer | „Mit deinem Vorrat passt gerade kein Rezept.“ | Link-Zeile „Was fehlt?“ → Unterseite „Was kann ich kochen?“ (Abschnitt „Fast alles da“) |

#### 3.1.6 Einkaufsliste

Zeile mit `IconTile` 32 `shopping_cart_rounded`: „12 Artikel offen“, Untertitel die ersten 3 Namen („Milch,
Eier, Butter …“) → Tab Einkauf. Leer: Titel „Nichts zu besorgen“, Untertitel „Tippe, um etwas aufzuschreiben.“
→ Tab Einkauf.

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
  - Rezept: Mini-Bild 44, Tageszeit klein über Titel, rechts „4 Port.“ bzw. in der Einheit des Rezepts
    („2 Bleche“, „1 Brot“, „12 Stück“; auch Hero-Karte und VoiceOver). Tippen → Rezeptdetail.
  - Freitext kursiv ohne Bild; gekocht: `check_circle_rounded` `herb`, Titel `inkSecondary`.
- Aktionen (langes Drücken): „Rezept öffnen“, „Gekocht“, „Menge ändern“ (Dialog „Menge ändern“, Stepper „Menge“), „Verschieben …“, „Löschen“
  (rot). Wischen löscht mit Rückgängig.
- **Rezept wählen** (Editor-Sheet): Suchfeld (ohne Autofokus), Rezeptzeilen; nach Auswahl Abschnitt „Menge“ mit
  Stepper (Start = „Ergibt“), rechts „Speichern“. **Freitext** (Dialog): Feld, Chips „Reste“, „Auswärts“, „Bestellt“.
- Überschriften und Aktionen über einem einheitenabhängigen Wert heißen **„Menge“** bzw. **„Menge ändern“**
  (passt zu „4 Portionen“ wie zu „2 Bleche“; auch in VoiceOver). Die Einheit „Portionen“ und die Kurzform
  „Port.“ bleiben.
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

- Großer Titel „Rezepte“, runder Hinzufügen-Button („Rezept hinzufügen“) → Auswahl-Sheet „Rezept hinzufügen“
  (3.4a), Suchfeld „Rezepte oder Zutaten suchen“.
- **Einstieg „Was kann ich kochen?“** direkt unter dem Suchfeld (12 Abstand): eigene Gruppe mit einer
  `GroupRow` (`IconTile` `eco_rounded`, `primarySoft`/`onPrimarySoft`, Chevron) → Unterseite 3.1.5a. Untertitel:
  „3 Rezepte mit allem da“ (bzw. „1 Rezept …“); sonst „Bei 2 Rezepten fehlt nur wenig“; sonst „Sieh nach, was dir
  noch fehlt“; ohne Vorrat „Erfasse deinen Vorrat, dann siehst du es hier.“ Nur sichtbar, wenn es Rezepte gibt und
  keine Suche läuft (bei Suche nur Trefferliste).
- Abschnitt „Ordner“: „Alle Rezepte“ (Anzahl rechts), „Favoriten“, Ordner alphabetisch (`folder_rounded`,
  Anzahl), letzte Zeile „Neuer Ordner“ (`create_new_folder_rounded`) → Dialog mit Feld, „Abbrechen“/„Anlegen“.
- Abschnitt „Zuletzt geändert“: 5 Rezeptzeilen. Bei Suche: nur Trefferliste (Titel und Zutaten).
- **Ordnerseite** (eigene Seite mit `LargeTitleScaffold`, Titel = Ordnername): Unterordner, dann Rezeptzeilen.
  Runder Hinzufügen-Button („Rezept hinzufügen“) → Auswahl-Sheet „Rezept hinzufügen“ (3.4a); das neue Rezept
  liegt danach im Ordner (auf „Favoriten“: ist Favorit), gleich welcher Weg gewählt wird.
  Leer: `folder_rounded`, „Noch keine Rezepte in diesem Ordner“, „Lege ein Rezept an oder verschiebe eins hierher.“
- Ein Rezept kann in mehreren Ordnern liegen und erscheint auf jeder dieser Ordnerseiten.
- Rezept-Aktionen: „Kochmodus“, „Zum Plan hinzufügen“, „Ordner …“, „Löschen“ (rot). Wischen löscht.
  „Ordner …“ öffnet ein Sheet „Ordner“ mit Mehrfachauswahl (Haken `check_rounded` `primary` rechts, Tippen
  schaltet um) und Primär-Button „Fertig“; Wegwischen ändert nichts.
- Leer: `menu_book_rounded`, „Noch keine Rezepte“, „Sammle deine Lieblingsgerichte an einem Ort.“, genau ein
  Primär-Button „Rezept hinzufügen“ → Auswahl-Sheet „Rezept hinzufügen“ (3.4a). Keine weiteren Buttons.

### 3.4 Rezeptdetail und Rezepteditor

**Detail** (eigene Seite): Leiste mit Zurück, `NavTextAction` „Bearbeiten“ und Mehr-Menü („Zum Plan
hinzufügen“, „Ordner …“, „Gekocht“, Trenner, „Rezept löschen“ rot).
- Kopfbild 4:3, Rand 16, Radius 20 (nur wenn vorhanden). Titel `headlineMedium`, Metazeile
  `labelMedium` `inkSecondary`: `schedule_rounded` „30 Min.“ · Ordnernamen (mehrere mit Komma).
- **„Ergibt“:** Gruppe mit Zeile „Ergibt“, Wert mit Einheit („4 Portionen“, „12 Stück“, „1 Kuchen“, „2 Bleche“), rechts
  zwei Kreise 36 `primarySoft` mit `remove_rounded`/`add_rounded` (Tap 44). Bei Abweichung Fußzeile
  „Mengen umgerechnet“ + Text-Button „Zurücksetzen“.
- **Zutaten:** je Zwischenüberschrift ein `GroupSectionTitle` (ohne: „Zutaten“) und eine Gruppe. Zeile: Menge
  in fester Spalte (`titleMedium`, so breit wie die längste Menge des Rezepts, mindestens 30 %, höchstens 50 %;
  die Menge bricht nie um, nur darüber hinaus „…“), Name `bodyLarge` – alle Namen bündig, der Platz des
  Statussymbols bleibt auch ohne Symbol frei, rechts Vorratsstatus: `check_circle_rounded`
  `herb` „vorrätig“, `error_outline_rounded` `warning` „zu wenig“, `radio_button_unchecked_rounded`
  `inkSecondary` „fehlt“, `help_outline_rounded` `inkSecondary` „bitte prüfen“ (Text als Semantics).
  Die letzte Zutatengruppe schließt mit Link-Zeilen untereinander ab (kein zusätzlicher Button, keine Auswahl):
  „Fehlendes auf die Einkaufsliste“ (nur wenn etwas fehlt) und „Alle Zutaten auf die Einkaufsliste“ (immer).
  Beide öffnen das Vorschau-Sheet mit Haken wie Wochenzutaten:
  - **Fehlendes:** Titel „Auf die Einkaufsliste“, nur fehlende Mengen; offene gleiche Artikel werden höchstens auf
    die benötigte Menge erhöht (`ensureAtLeast`).
  - **Alle Zutaten:** Titel „Alle Zutaten“, darüber Fußzeile „Für 4 Portionen“ (eingestellte Menge, Umrechnung
    wie in der Zutatenliste), alle Zutaten unabhängig vom Vorrat, gleiche Zutaten zusammengefasst, Wasser entfällt.
    Prise/„nach Geschmack“ vorab abgewählt mit Untertitel „Nach Geschmack“. Steht ein Artikel schon offen auf der
    Liste, Untertitel „Steht drauf – wird erhöht“: Die Menge wird **addiert** (`addAll`, Einheiten in
    der Grundeinheit umgerechnet), kein doppelter Eintrag.
- **Zubereitung:** nummerierte Schritte in einer Gruppe, Nummer im Kreis 28 `primarySoft`/`onPrimarySoft`
  (800), Text `bodyLarge`, Schrittfoto Radius 14 darunter.
- **Notizen:** Karte `surface`, Innenabstand 16. Unten fixiert über Safe Area: Primär-Button „Kochmodus
  starten“ (`play_arrow_rounded`), Rand 16, dahinter Verlauf `background` 0 → 100 % über 24.

**Editor** (Editor-Sheet „Neues Rezept“ / „Rezept bearbeiten“, Pflicht: Titel):
1. Foto 4:3 (`primarySoft`, `add_a_photo_rounded`, „Foto hinzufügen“) → „Foto aufnehmen“, „Aus Fotos
   wählen“, ggf. „Foto entfernen“ (rot). 2. Titel („z. B. Gemüsecurry“), Ordner (alle zugeordneten, mit
   Komma; Tippen → Mehrfachauswahl wie „Ordner …“), Zubereitungszeit (Min.).
3. „Ergibt“: Zahl + Einheit genau **Portionen / Stück / Kuchen / Brote / Bleche** als Reihe `ChoiceChip`
   (`Wrap`, Abstand 8, bricht bei großer Schrift um; gewählt `primary`/`onPrimary`, nie Grün). Kein
   `SegmentedButton`: fünf Felder passen auf 393 pt nicht. Tap-Fläche ≥ 44 (Chip 36 + Tap-Ziel 48),
   VoiceOver sagt „ausgewählt“. Anzeige immer mit Singular/Plural („1 Blech“, „2 Bleche“, „1 Brot“).
4. „Zutaten“: je Zeile ein Feld („250 g Mehl“). Darunter Text-Buttons „Zutat hinzufügen“ und
   „Zwischenüberschrift hinzufügen“; Zwischenüberschrift als Zeile 15/800 mit Hinweis „z. B. Für den Teig“.
   Umsortieren per Ziehgriff `drag_handle_rounded` rechts, Löschen per Wischen.
5. „Zubereitung“: mehrzeiliges Feld je Schritt („Schritt 1“ …), „Schritt hinzufügen“, Schrittfoto optional.
   Umsortieren wie bei den Zutaten per Ziehgriff `drag_handle_rounded` rechts oben neben dem Feld (44 × 44,
   `inkSecondary`), Nummern aktualisieren sich sofort; Löschen per Wischen. Das Schrittfoto gehört zum
   Schritt und wandert beim Verschieben mit; der gespeicherte Foto-Index ergibt sich beim Speichern aus der
   Reihenfolge (auch nach Löschen eines Schritts). 6. „Notizen“.
   Für Zutaten und Schritte gilt: Berühren des Ziehgriffs schließt die Tastatur (Text bleibt erhalten);
   VoiceOver-Aktionen „Nach oben“ und „Nach unten“ (nur, wo möglich) zusätzlich zu „Löschen“ bzw.
   „Schritt löschen“.

### 3.4a Rezept übernehmen (Scan, Foto, Screenshot, Text)

Texterkennung und Zuordnung laufen ausschließlich auf dem Gerät. Kein Import über Links.
- **Einheitlicher Einstieg:** Jeder Weg zu einem neuen Rezept öffnet dieses Auswahl-Sheet: „+“ auf Rezepte
  und auf Ordnerseiten, leerer Zustand der Rezepte, Willkommenskarte „Erstes Rezept anlegen“ und Hero-Karte
  „Rezept anlegen“ auf Heute (`showAddRecipeOptions`). Den Editor direkt öffnen nur Bearbeiten (Detail,
  Kochmodus). Von einer Ordnerseite aus belegt jeder Weg Ordner bzw. Favorit im Editor vor.
- **Auswahl-Sheet „Rezept hinzufügen“** (`showOptionsSheet`): ganz oben „Kochbuchseite scannen“
  (`document_scanner_rounded`, Untertitel „Mit der Kamera, auch mehrere Seiten“) – nur sichtbar, wenn
  Texterkennung und Dokumentenscanner verfügbar sind (nicht im Simulator, nicht auf Android);
  „Neues Rezept“ (`edit_note_rounded`) → Editor;
  „Aus Foto oder Screenshot“ (`photo_library_rounded`, Untertitel „Bis zu 4 Bilder, Text wird auf dem iPhone
  erkannt“) – nur sichtbar, wenn die Texterkennung verfügbar ist (iOS; Android blendet sie aus); „Text
  einfügen“ (`content_paste_rounded`, Untertitel „z. B. aus einer Nachricht oder Notiz“).
- **Kochbuchseite scannen:** Apples Dokumentenscanner (`VNDocumentCameraViewController`, Vollbild über der
  App) mit automatischer Kantenerkennung, Entzerrung, mehreren Seiten und „Sichern“. Reihenfolge der Seiten =
  Reihenfolge im Rezept; ausgewertet werden höchstens 6 Seiten. Bei mehr Seiten steht im Hinweis der
  Prüfansicht zusätzlich „Ausgewertet wurden die ersten 6 von 8 Seiten.“ Die Seiten sind bereits gerade;
  die Spaltenerkennung bleibt aktiv. Danach wie bei Fotos: Dialog „Text wird erkannt …“, Prüfansicht.
  Abbrechen im Scanner: keine Meldung, nichts ändert sich. Kein Text: „Auf der Seite wurde kein Text erkannt.“
  (mehrere: „Auf den Seiten …“). Fehler: „Der Scan konnte nicht übernommen werden. Bitte versuche es noch
  einmal.“ bzw. bei der Erkennung „… oder scanne die Seite erneut.“ Kamera verboten: SnackBar „Erlaube
  FoodLog in den Einstellungen den Zugriff auf die Kamera, um Kochbuchseiten zu scannen.“ Die Seiten liegen
  nur als temporäre Dateien vor und werden nach dem Schließen des Editors gelöscht.
- **Aus Foto oder Screenshot:** Fotomediathek mit Mehrfachauswahl (bis 4, Reihenfolge der Auswahl = Reihenfolge
  im Rezept, z. B. ein Rezept über zwei Screenshots). Während der Erkennung Dialog mit Spinner „Text wird erkannt
  …“ (nicht wegtippbar). Kein Text: SnackBar „Auf dem Bild wurde kein Text erkannt.“ (mehrere Bilder: „Auf den
  Bildern …“). Fehler: „Der Text konnte nicht erkannt werden. Bitte versuche es noch einmal oder wähle ein
  schärferes Bild.“ Die Bilder werden nach dem Schließen des Editors gelöscht.
- **Text einfügen:** Editor-Sheet „Text einfügen“, rechts „Weiter“ (aktiv, sobald Text da ist). Text-Button
  „Aus Zwischenablage einfügen“ (`content_paste_rounded`) über einem Feld „Rezepttext“ (12 Zeilen,
  Hinweis „Titel, Zutaten und Zubereitung“), Fußzeile zur Auswertung auf dem Gerät. Leere Zwischenablage:
  „In der Zwischenablage ist kein Text.“ Nichts erkannt: „Im Text wurde kein Rezept erkannt.“
- **Prüfansicht** = Rezept-Editor „Neues Rezept“, vorbefüllt, nichts gespeichert, kein Autofokus. Oben Hinweis
  (Rand 16, Innenabstand 12, `primarySoft`, Radius `m`, `auto_awesome_rounded` `onPrimarySoft`):
  „Automatisch erkannt – bitte prüfen.“ (`titleSmall`), ggf. darunter „2 Zeilen stehen unten unter „Nicht
  zugeordnet“.“ Abbrechen fragt immer „Änderungen verwerfen?“.
- **Englische Rezepte** (z. B. gescannte englischsprachige Kochbücher): Die Sprache wird am Text erkannt
  (`RecipeLanguages.detect`, Deutsch/Englisch, im Zweifel Deutsch; `RecipeDraft.language`). Erkannt werden
  englische Überschriften (Ingredients, Method, Directions, Instructions, Preparation, Steps, Notes/Tips,
  „For the dough/filling …“, „To serve“), „Serves 4“, „Makes 24 cookies“, „Yield: 8 servings“, Prep/Cook/
  Bake/Total time, Schritte „Step 1“/„1.“ sowie Mengen mit cup, tbsp/T, tsp/t, oz, fl oz, lb, pint, quart,
  stick, pinch, dash, handful, can, clove, bunch, Brüchen („1 1/2“, „1½“) und Bereichen („2 to 3“).
  Standard: **Mengen umgerechnet** (`MetricConversion`): oz/lb → g, fl oz/pint/quart → ml, cup → ml bei
  Flüssigkeiten bzw. → g bei bekannten trockenen Zutaten (Dichtetabelle, 1 US-Cup = 240 ml, 1 stick Butter
  = 113 g), tbsp → EL, tsp → TL, pinch → Prise, clove → Zehe, can → Dose (Größe in g). Rundung: g unter 10 auf
  1 g, sonst auf 5 g; ml unter 100 auf 5 ml, sonst auf 10 ml; ab 1000 kg bzw. l. Im Text °F → °C (auf 5 °C),
  „gas mark 4“ → „180 °C“ (steht schon °C im Text, bleibt alles), Formgrößen „9-inch“ → „9-inch (23 cm)“.
  Zutatennamen bleiben im Original. Deutsche Rezepte werden nie umgerechnet.
  Der Hinweis der Prüfansicht zeigt zusätzlich „Englisches Rezept erkannt.“ und „Mengen in g/ml
  umgerechnet.“ (ausgeschaltet: „Mengen wie im Original.“). Darunter der Bereich für Aktionen der Übernahme:
  Zeile „Mengen umrechnen“ (`bodyLarge` 600 `onPrimarySoft`, Schalter rechts, ganze Zeile tippbar, min. 44 pt,
  für VoiceOver ein Element). Nur sichtbar, wenn etwas umzurechnen ist (britische Rezepte in g/ml: nur der
  Sprachhinweis). Umschalten tauscht Zutaten, Schritte und Notizen zwischen umgerechnet und Original, solange
  nicht gespeichert ist; bereits bearbeitete Zeilen bleiben, wie sie sind.
- **Ins Deutsche übersetzen** (nur englischer Entwurf und nur, wenn die Übersetzung auf dem Gerät
  verfügbar ist – auch mit noch zu ladendem Sprachpaket; sonst ausgeblendet): Aktion unter „Mengen umrechnen“
  im Hinweis, `translate_rounded` 22 + „Ins Deutsche übersetzen“ (`bodyLarge` 600 `onPrimarySoft`, min. 44 pt,
  ganze Zeile tippbar, für VoiceOver ein Button). Tippen → Dialog „Wird übersetzt …“ (Spinner, nicht
  wegtippbar) mit „Abbrechen“. Übersetzt wird mit Apples Translation-Framework ausschließlich auf dem Gerät
  (`RecipeTranslator`, Kanal `foodlog/translation`); fehlt das Sprachpaket, zeigt das System beim ersten Mal
  selbst den Dialog zum Laden. Übersetzt werden Titel, Zwischenüberschriften, Schritte, Notizen, „Nicht
  zugeordnet“ und bei Zutaten nur der Name: Menge und Einheit werden vorher abgetrennt und bleiben
  unverändert („250 g all-purpose flour“ → „250 g Weizenmehl“), tbsp/tsp heißen danach EL/TL
  (`RecipeTranslation.splitIngredient`). Beide Fassungen (umgerechnet und Original) werden übersetzt, damit
  „Mengen umrechnen“ weiter funktioniert. Danach zeigt der Hinweis statt „Englisches Rezept erkannt.“ den Text
  „Ins Deutsche übersetzt – bitte prüfen.“ und die Aktion `undo_rounded` „Original anzeigen“ (zurück zur
  englischen Fassung, solange nicht gespeichert ist; erneutes Übersetzen nutzt das vorhandene Ergebnis).
  **Bearbeitete Zeilen** werden nicht übersetzt und nicht überschrieben, ohne Rückfrage. Entscheidung: gleiche
  Regel wie beim Schalter „Mengen umrechnen“; eine eigene Eingabe ist wertvoller als die Übersetzung, eine
  Rückfrage je Zeile wäre lästig, und der Hinweis fordert ohnehin zum Prüfen auf. Fehler: Abbrechen oder
  abgelehnter Download → keine Meldung, alles bleibt; nicht unterstützt → SnackBar „Die Übersetzung ist auf
  diesem Gerät nicht verfügbar.“, Aktion verschwindet; sonst „Das Rezept konnte nicht übersetzt werden.
  Bitte versuche es noch einmal.“
- **Nicht zugeordnet** (nur mit unsicheren Zeilen, zwischen Zubereitung und Notizen): Abschnittstitel mit
  Text-Button „2 Zeilen“ und `expand_less_rounded`/`expand_more_rounded` zum Ein- und Ausklappen (anfangs
  offen). Je Zeile eine `GroupRow` (`bodyLarge`, rechts `more_horiz_rounded`); Tippen → Sheet „Zeile
  übernehmen“: „Als Zutat“, „Als Schritt“, „Zu den Notizen“, „Verwerfen“ (rot). Fußzeile: „Tippe auf eine
  Zeile, um sie als Zutat, Schritt oder Notiz zu übernehmen. Nicht übernommene Zeilen werden nicht
  gespeichert.“ Entscheidung: eigene Zuordnung statt „als letzter Schritt anhängen“, weil unsichere Zeilen
  meist Schlagworte, Zutaten aus Tabellen oder Hinweise sind und als Schritt im Kochmodus stören würden.
- **Rezeptfoto aus der Übernahme:** Nur auf ausdrücklichen Wunsch (auch beim Scan: erste Seite). Im Foto-Sheet des Editors steht zusätzlich
  „Erstes Bild der Übernahme“ (`image_rounded`); es wird dann wie jedes Foto als Kopie gespeichert.

### 3.5 Vorrat

- Großer Titel „Vorrat“, runder Hinzufügen-Button („Vorrat hinzufügen“), Suchfeld. Abschnitte (leere
  ausblenden): „Nicht mehr verzehren“, „Bald verbrauchen“, „Vorrat“ (A–Z), „Immer im Haus – aufgebraucht“.
- **Zeile:** Name `titleMedium` (Grundvorrat mit `push_pin_rounded` 14 `inkSecondary` davor), Untertitel
  Menge und Lagerort („500 g · Kühlschrank“), rechts Status-Badge (Abschnitt 4).
- Wischen von links: „Aufgebraucht“ (Fläche `herb`, Icon `check_rounded` und Text in `onHerb`). Grundvorrat: Menge 0 und automatisch auf die Einkaufsliste,
  SnackBar „Auf die Einkaufsliste gesetzt“ + „Rückgängig“. Wischen von rechts: Löschen.
- **Vorratseintrag** (Editor-Sheet, Pflicht: Name): Name; Menge + Einheit; Segment-Auswahl „Haltbarkeit“
  **MHD | Verbrauch bis | Keins** (MHD als häufigster Fall zuerst; Vorschlag aus der Abteilung; Zeile
  darunter und Hinweise schreiben „Verbrauchsdatum“ aus); Datumszeile; Fußzeile je Auswahl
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
  `inkSecondary`. Abgehakt: `check_circle_rounded` `herb`, Text `inkSecondary` durchgestrichen, nach 1 s
  in den einklappbaren Abschnitt „Erledigt (n)“. Aktionen: „Bearbeiten“, „Abteilung ändern“, „Löschen“.
- „Immer im Haus – fehlt“ (vor „Erledigt“): Grundvorrat mit Menge 0, Tonal-Button „Hinzufügen“. „Erledigte
  entfernen“ → Sheet „In den Vorrat übernehmen“ (frische Abteilungen fragen nach dem Datum) / „Nur entfernen“.
- Sobald ein Artikel abgehakt ist (auch während der 1 s an seinem Platz): über „Erledigt“ volle Breite
  Tonal-Button „In den Vorrat übernehmen (n)“ mit `kitchen_rounded`, n = alle abgehakten Artikel; gleicher
  Ablauf wie im Sheet, Meldung „n Artikel in den Vorrat übernommen“ mit „Rückgängig“. Bei großer Schrift
  ohne Icon, Rundung `m` statt Pille.
- **Mikrofon:** `mic_none_rounded` (Label „Spracheingabe“), nur sichtbar, wenn Spracherkennung **auf dem Gerät**
  für Deutsch verfügbar ist, sonst ausgeblendet (nicht ausgegraut). Aufnahme: `mic_rounded` weiß auf
  Kreis `error`, Platzhalter „Ich höre zu …“, Live-Text im Feld. Darunter `bodySmall` `inkSecondary` „Sprich
  einfach weiter – tippe auf Fertig, wenn du alles hast.“ mit Text-Button „Fertig“. Sprechpausen beenden die
  Aufnahme nicht; Ende per „Fertig“, Tippen aufs Mikrofon, nach 8 s ohne neuen Text oder nach 2 min.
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

### 3.9 Farbeinsatz in allen Screens (Übersicht)

Alle Screens verwenden ausschließlich Tokens; mit dem Tausch der Werte in `foodlog_colors.dart` sind sie
automatisch umgestellt. Zusätzlich gilt:

| Bereich | Vorgabe |
|---|---|
| Tab-Leiste | `surface`, aktiv `primary` + Label 800, inaktiv `inkSecondary` + 600 (unverändert, nur neue Werte) |
| Große Titel, Navigationsleiste | Hintergrund `background`, Zurück/Icons/Text-Aktionen `primary` |
| Listen und Gruppen | `IconTile` überall `primarySoft`/`onPrimarySoft` (bisher Icon in `primary`); Chevron `inkSecondary` 50 %; Link-Zeilen `primary` |
| Erledigt / vorhanden | `herb`: abgehakte Einkaufsartikel, „vorrätig“ im Rezeptdetail, „Alles da“, „Gekocht“ im Essensplan und auf Heute, erledigte Schritte der Willkommenskarte, Wischaktion „Aufgebraucht“ (`herb`/`onHerb`) |
| Auswahl (Steuerelemente) | bleibt `primary`: Auswahlhaken `check_rounded` in Sheets und Einstellungen, Checkboxen in „Zutaten der Woche“ und „Aus dem Vorrat abziehen“, Schalter, gewählte Chips |
| Kochmodus | Hintergrund `background`, Fortschritt `primary` auf `line`, Timer-Pillen `primarySoft`/`onPrimarySoft`, abgelaufen `error`/`onError`, „Weiter“ primär, „Zurück“ tonal |
| Mehr, Einstellungen, Backup | Zeilen mit `IconTile` (`primarySoft`/`onPrimarySoft`), Hinweise `inkSecondary` |
| Leere Zustände | `EmptyState` mit Kreis `primarySoft` und Icon `onPrimarySoft`; auf Heute `EmptyCard` (2.7) |
| Badges | siehe Abschnitt 4; Badge „Heute“ im Essensplan `primarySoft`/`onPrimarySoft` |
| Fehler, Löschen | `error`/`onError`/`errorSoft` (Werte unverändert) |
| SnackBar, Scrim, Schatten | Tokens aus 1.1 und 1.5 |

## 4. Haltbarkeit und Statusfarben

Verbrauchsdatum ist **streng** (rot, nach Ablauf nicht mehr essen, zählt nicht als vorrätig), MHD ist
**mild** (Bernstein, „prüfen“). Bernstein (`warning`) ist bewusst gelblicher als der Zimt-Akzent, damit Hinweise
nicht wie Bedienelemente aussehen. Die Kurzform „Verbr.“ bzw. „MHD“ steht immer im Badge, damit der Unterschied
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
`#F7F1E8`, „Dark“ `#1A1411`) in `LaunchScreen.storyboard`, `LaunchImage` entfernen.

## 7. Barrierefreiheit (Prüfliste)

- Kontraste wie in 1.1. Status nie nur über Farbe (Badge-Text, Icon-Form, Semantics).
- Dynamic Type bis 310 % ohne Abschneiden; Titel dürfen umbrechen. Ab Faktor > 1,35 stehen Zeilen mit
  rechtem Zusatz (Menge, Badge, Portionen) untereinander, Aktionszeilen und Kochmodus-Buttons ebenfalls.
- Tap-Flächen ≥ 44 × 44 (auch Haken, Stepper, Mikrofon). „Bewegung reduzieren“
  (`MediaQuery.disableAnimations`): Wischen und Abhaken nur überblenden.
- VoiceOver: Deko `ExcludeSemantics` (auch Kochtopf-Illustration und Fortschritts-Segmente); Wisch-/Halteaktionen auch als `customSemanticsActions`. Beispiele: „Milch, 2 Liter, nicht erledigt“ (Hinweis „Doppeltippen zum
  Abhaken“) · „Hackfleisch, 500 Gramm, Verbrauchsdatum überschritten, nicht mehr verzehren“ · „Montag,
  Mittag, Gemüsecurry, 4 Portionen“ bzw. „Montag, Mittag, nicht geplant“ · Stepper „Ergibt, 4 Portionen“
  (adjustable, „Erhöhen“/„Verringern“) · Kochmodus: Schrittwechsel kündigt den neuen Text an.

## 8. Abnahme

Prüfung in Hell und Dunkel, mit normaler und größter Schrift: Heute (Willkommenskarte offen, teilweise erledigt
und „Alles bereit“; Hero-Karte in den Zuständen H1–H5; Gruß zu allen drei Tageszeiten; leere Kochvorschläge in
allen drei Fällen), Essensplan mit allen
Sheets, Rezepte/Ordner/Detail/Editor, Vorrat mit allen Badges, Einkauf mit Mikrofon, Kochmodus mit Timern,
Mehr/Einstellungen/Backup/Datenschutzerklärung, App-Icon (hell, dunkel, getönt), Startbildschirm.
