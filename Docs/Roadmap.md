# FoodLog – Planung für die nächsten Updates

Stand: 12. Dezember 2026. Version 1.0 ist in Arbeit.
Die folgenden Neuerungen sind für die Zeit nach dem Release vorgesehen.

## In 1.0 enthalten

- **Rezept aus Foto, Screenshot oder Text übernehmen** (Schritt 1)
  Texterkennung ausschließlich auf dem Gerät (Apple Vision, ohne Netzwerk). Quellen: Bilder
  aus der Fotomediathek (bis zu 4, z. B. Screenshots aus Rezept-Apps oder sozialen Netzwerken,
  Fotos von Kochbuchseiten) und eingefügter Text. FoodLog ordnet Titel, Zutaten und Zubereitung
  zu (auch zweispaltige Seiten ohne Überschriften: Zutatenspalte mit umbrochenen Zeilen, ein
  Schritt je Absatz, Einleitung und Hinweise als Notiz) und füllt den Rezept-Editor vor;
  gespeichert wird erst nach Prüfung durch die Person.
  Kein Import über Links von Rezeptseiten (bewusst ausgeschlossen, die App bleibt ohne
  Netzwerkzugriff).
- **Kamera-Dokumentenscan für Rezepte** (Schritt 2)
  Kochbuchseiten direkt mit der Kamera scannen (VisionKit-Dokumentenscanner mit
  Kantenerkennung und Entzerrung, auch mehrere Seiten, bis zu 6 werden ausgewertet). Die
  Seiten laufen durch dieselbe Texterkennung, Zeilenordnung und Zuordnung wie Bilder aus der
  Fotomediathek (Quelle `RecipeImageSource.documentScan`).
- **Englischsprachige Rezepte übernehmen** (Schritt 3)
  Englische Kochbücher und Rezepttexte werden erkannt (Sprache, Überschriften, „Serves“/„Makes“,
  Zeiten, Mengen mit cups, tbsp, oz, lb, sticks, Brüchen und Bereichen). Mengen werden
  standardmäßig in g/ml umgerechnet (abschaltbar in der Prüfansicht), Temperaturen von °F und
  Gasstufe in °C, Formgrößen in Zoll erhalten Zentimeter.
- **Englische Rezepte ins Deutsche übersetzen** (Schritt 4)
  In der Prüfansicht „Ins Deutsche übersetzen“ (Apples Translation-Framework
  ausschließlich auf dem Gerät; das Sprachpaket lädt bei Bedarf das System). Übersetzt werden
  Titel, Zutatennamen, Zwischenüberschriften, Schritte, Notizen und nicht zugeordnete Zeilen;
  Mengen bleiben unverändert, tbsp/tsp heißen EL/TL. „Original anzeigen“ führt zurück.

## Update 1.1

1. **Wochenplan direkt im Tab „Heute“**
   Prüfen, ob die Wochenansicht statt als eigene Seite direkt im Tab erscheinen soll.
2. **Backformen umrechnen**
   Formgröße als Feld im Rezept, Umrechnung über die Fläche (rund und eckig, Blech),
   mit Hinweis zur Backzeit.
3. **Eigene Reihenfolge der Abteilungen**
   Abteilungen der Einkaufsliste passend zum eigenen Supermarkt sortieren.

## Weitere Ideen

4. **Freier Skalierfaktor** (×0,5 / ×1,5 / ×2) zusätzlich zu „Ergibt“.
5. **Backangaben als eigene Felder** – Temperatur und Ofenart (Ober-/Unterhitze, Umluft),
   getrennte Arbeits-, Geh-, Ruhe- und Backzeit.
6. **Bäckerprozente** und Umrechnung Frischhefe ↔ Trockenhefe.
7. **Allergene und Merkmale** pro Rezept (14 EU-Hauptallergene, vegetarisch, vegan).
8. **Haltbarkeit erweitern** – „geöffnet am“, Einfrierdatum, Mindestbestand mit Nachkauf-Vorschlag.

## Später

9. **Verschlüsseltes Backup** mit Passwort.
10. **Englische Sprache** der App-Oberfläche.
