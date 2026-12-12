/// Ordnet Rezepttext (aus der Texterkennung oder eingefügt) den Feldern
/// eines Rezepts zu: Titel, Zutaten mit Zwischenüberschriften, Schritte,
/// Notizen, „Ergibt“ und Zubereitungszeit.
///
/// Die Zuordnung ist eine Heuristik. Das Ergebnis wird immer im
/// Rezept-Editor geprüft, bevor etwas gespeichert wird. Zeilen, die keinem
/// Feld sicher zugeordnet werden können, landen in [RecipeDraft.unassigned].
library;

import '../data/models/recipe.dart';
import 'quantity.dart';
import 'units.dart';

/// Vorschlag für ein neues Rezept; noch nicht gespeichert.
class RecipeDraft {
  const RecipeDraft({
    this.title = '',
    this.ingredients = const [],
    this.steps = const [],
    this.notes = '',
    this.yieldCount,
    this.yieldUnit,
    this.minutes,
    this.unassigned = const [],
  });

  final String title;
  final List<IngredientEntry> ingredients;
  final List<String> steps;

  /// Einleitung, Tipps, Schwierigkeit oder Nährwerte.
  final String notes;

  /// Erkanntes „Ergibt“ oder `null`.
  final int? yieldCount;
  final YieldUnit? yieldUnit;

  /// Erkannte Zubereitungszeit in Minuten oder `null`.
  final int? minutes;

  /// Zeilen ohne sichere Zuordnung, in der Reihenfolge des Textes.
  final List<String> unassigned;

  /// `true`, wenn nichts erkannt wurde.
  bool get isEmpty =>
      title.isEmpty &&
      ingredients.isEmpty &&
      steps.isEmpty &&
      notes.isEmpty &&
      unassigned.isEmpty;
}

enum _Section { prelude, ingredients, steps, notes }

/// Eine bereinigte Zeile. [number] ist die Nummer eines Schritts („1.“,
/// „Schritt 2“, „3️⃣“), [marked] steht für ein Aufzählungszeichen oder ein
/// Emoji am Anfang.
class _Line {
  _Line(this.text, {this.marked = false, this.number});

  String text;
  final bool marked;
  final int? number;
}

abstract final class RecipeTextParser {
  /// Zerlegt [text] in einen Rezeptvorschlag.
  static RecipeDraft parse(String text) => _Parser(_prepare(text)).run();

  // ---------------------------------------------------------------------
  // Vorbereitung: Störzeilen entfernen, Zeichen vereinheitlichen,
  // Aufzählungen und Nummern erkennen, Silbentrennung zusammenführen.
  // ---------------------------------------------------------------------

  /// Zeilen in Reihenfolge; `null` steht für eine Leerzeile (Absatz).
  static List<_Line?> _prepare(String text) {
    final result = <_Line?>[];
    for (final raw in text.split(RegExp(r'\r\n|\r|\n'))) {
      final line = _clean(raw);
      if (line == null) continue;
      if (line.text.isEmpty && line.number == null) {
        if (result.isNotEmpty && result.last != null) result.add(null);
        continue;
      }
      result.add(line);
    }
    while (result.isNotEmpty && result.last == null) {
      result.removeLast();
    }
    return _joinHyphenated(result);
  }

  static final RegExp _keycap = RegExp('(\\d)\uFE0F?\u20E3');
  // Emojis und Bildzeichen: Symbole und Piktogramme, Flaggen, Hautfarben,
  // Uhren, Sterne, Dingbats sowie Variantenwähler und Verbinder.
  static const String _emojiRanges =
      '\u{1F000}-\u{1FAFF}\u2600-\u27BF\u231A\u231B\u23E9-\u23FA'
      '\u2B00-\u2BFF\u2934\u2935\u3030\u303D\u3297\u3299'
      '\u00A9\u00AE\u2122\u{E0020}-\u{E007F}';
  static final RegExp _emoji = RegExp(
    '[$_emojiRanges\uFE0E\uFE0F\u200D\u20E3]',
    unicode: true,
  );
  static final RegExp _leadingEmoji = RegExp(
    '^\\s*[$_emojiRanges]',
    unicode: true,
  );
  static final RegExp _url = RegExp(
    r'(?:https?://|www\.)\S+|\b\S+\.(?:de|com|net|org|at|ch)/\S*',
    caseSensitive: false,
  );
  static final RegExp _hashtag = RegExp(r'#[\p{L}\p{N}_]+', unicode: true);
  static final RegExp _mention = RegExp(r'@[\p{L}\p{N}_.]+', unicode: true);
  static final RegExp _bullet = RegExp(r'^[•·▪▫◦○●■□▢☐☑✓✔➤►▶→‣⁃*+\-–—]+\s*');
  static final RegExp _stepWord = RegExp(
    r'^(?:schritt|step)\s*(\d{1,2})\s*[:.)\-–]?\s*',
    caseSensitive: false,
  );
  static final RegExp _stepNumber = RegExp(r'^(\d{1,2})\s*[.)]\s*(?=\D|$)');

  // Zeilen aus sozialen Netzwerken ohne Rezeptinhalt.
  static final RegExp _noise = RegExp(
    r'^(?:'
    r'antworten|folgen|gefolgt|abonnieren|abonniert|teilen|speichern|'
    r'gespeichert|kommentieren|kommentar hinzufügen.*|nachricht senden|'
    r'mehr( anzeigen)?|weniger( anzeigen)?|übersetzung anzeigen|'
    r'original-?audio.*|gesponsert|werbung|anzeige|rezept:?|'
    r'(alle )?[\d.,]+\s*(tsd\.?|k|mio\.?)?\s*'
    r'(kommentare?|antworten|likes?|gefällt mir(-angaben)?|mal geteilt|'
    r'geteilt|aufrufe|views|shares?|wiedergaben)( ansehen| anzeigen)?|'
    r'gefällt [\d.,]+\s*(tsd\.?|k|mio\.?)?\s*(mal|personen)|'
    r'gefällt \S+ und [\d.,]+ weiteren( personen)?|'
    r'vor [\d.,]+ (sekunden?|minuten?|stunden?|tagen?|wochen?|monaten?)|'
    r'\d{1,3}(?:[.,]\d{3})+|[\d.,]+\s*(?:tsd\.?|k|mio\.?)'
    r')$',
    caseSensitive: false,
  );
  static final RegExp _linkInBio = RegExp(
    r'link in (der |meiner )?bio|rezept (im|unter dem) link|'
    r'link im profil',
    caseSensitive: false,
  );
  static final RegExp _userName = RegExp(r'^[a-z][a-z0-9._]{2,29}$');

  static _Line? _clean(String raw) {
    var text = raw
        .replaceAll(' ', ' ')
        .replaceAll('\t', ' ')
        .replaceAll(RegExp('[​‌⁠­]'), '');
    // „1️⃣“ als Schrittnummer, bevor Emojis entfernt werden.
    text = text.replaceAllMapped(_keycap, (match) => '${match[1]}. ');
    text = text.replaceAll('🔟', '10. ');
    final emojiFirst = _leadingEmoji.hasMatch(text);
    // Zeilen mit @-Namen sind Kommentare oder Verweise auf andere Konten.
    if (_linkInBio.hasMatch(text) || _mention.hasMatch(text)) return null;
    text = text
        .replaceAll(_url, ' ')
        .replaceAll(_hashtag, ' ')
        .replaceAll(_emoji, ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    // „… mehr“ am Ende gekürzter Beschreibungen.
    text = text.replaceFirst(RegExp(r'\s*(?:…|\.\.\.)\s*mehr$'), '…').trim();
    // Hervorhebungen aus Markdown oder Messengern („**Zutaten**“).
    text = text
        .replaceAll(RegExp(r'^(?:\*\*|__|~~|==)|(?:\*\*|__|~~|==)$'), '')
        .replaceAll(RegExp(r'^[|·•]\s*$'), '')
        .trim();
    if (text.isEmpty) return raw.trim().isEmpty ? _Line('') : null;
    if (_noise.hasMatch(text)) return null;
    // Benutzernamen ohne @ („kuechen_zauber“, „koch.liebe“), nicht aber
    // Abkürzungen wie „evtl.“.
    if (_userName.hasMatch(text) &&
        RegExp(r'[_\d]|[a-z]{2,}\.[a-z]{2,}').hasMatch(text)) {
      return null;
    }

    final stepWord = _stepWord.firstMatch(text);
    if (stepWord != null) {
      return _Line(
        text.substring(stepWord.end).trim(),
        number: int.parse(stepWord[1]!),
      );
    }
    final stepNumber = _stepNumber.firstMatch(text);
    if (stepNumber != null) {
      return _Line(
        text.substring(stepNumber.end).trim(),
        number: int.parse(stepNumber[1]!),
      );
    }
    final bullet = _bullet.firstMatch(text);
    if (bullet != null && bullet.end < text.length) {
      return _Line(text.substring(bullet.end).trim(), marked: true);
    }
    if (bullet != null) return null;
    return _Line(text, marked: emojiFirst);
  }

  static const Set<String> _conjunctions = {'und', 'oder', 'bzw', 'sowie'};

  /// Führt am Zeilenende getrennte Wörter zusammen: „Zwie-“ + „beln“ wird
  /// „Zwiebeln“, „Vanille-“ + „Zucker“ wird „Vanille-Zucker“. „Obst- und
  /// Gemüse…“ bleibt getrennt.
  static List<_Line?> _joinHyphenated(List<_Line?> lines) {
    final result = <_Line?>[];
    for (final line in lines) {
      final previous = result.lastOrNull;
      if (line != null &&
          previous != null &&
          line.number == null &&
          !line.marked &&
          RegExp(r'\p{L}-$', unicode: true).hasMatch(previous.text)) {
        final firstWord = line.text.split(' ').first;
        final startsLower = RegExp(
          r'^\p{Ll}',
          unicode: true,
        ).hasMatch(line.text);
        final startsUpper = RegExp(
          r'^\p{Lu}',
          unicode: true,
        ).hasMatch(line.text);
        if (startsLower &&
            !_conjunctions.contains(firstWord.replaceAll('.', ''))) {
          previous.text =
              previous.text.substring(0, previous.text.length - 1) + line.text;
          continue;
        }
        if (startsUpper) {
          previous.text += line.text;
          continue;
        }
      }
      result.add(line);
    }
    return result;
  }
}

/// Ablauf der Zuordnung für einen Text.
class _Parser {
  _Parser(this.lines);

  final List<_Line?> lines;

  String title = '';
  final List<IngredientEntry> ingredients = [];

  /// Zeilen der Zubereitung inklusive Absätzen (`null`); zu Schritten
  /// zusammengesetzt wird erst am Ende.
  final List<_Line?> stepLines = [];
  final List<String> notes = [];
  final List<String> unassigned = [];
  int? yieldCount;
  YieldUnit? yieldUnit;
  final Map<String, int> times = {};
  _Section section = _Section.prelude;

  /// Der Text hat eine Überschrift für die Zubereitung; dann wechseln die
  /// Zutaten nicht schon vorher heuristisch zu den Schritten.
  late final bool hasStepsHeading = lines.any(
    (line) =>
        line != null &&
        line.number == null &&
        _Headings.of(line.text)?.section == _Section.steps &&
        _Meta.timesOf(line.text, allowPlain: false) == null,
  );

  /// Die letzte Zutat darf durch eine Folgezeile ergänzt werden.
  bool ingredientOpen = false;

  /// Ungekürzter Text der letzten Zutat (mit Komma am Ende), damit eine
  /// Folgezeile erkannt und angehängt werden kann.
  String lastIngredientRaw = '';

  /// Die letzte Notiz darf durch eine Folgezeile ergänzt werden.
  bool noteOpen = false;

  RecipeDraft run() {
    var index = _readTitle();
    for (; index < lines.length; index++) {
      final line = lines[index];
      if (line == null) {
        _paragraph();
      } else {
        _handle(line);
      }
    }
    return RecipeDraft(
      title: title,
      ingredients: _trimHeadings(ingredients),
      steps: _assembleSteps(stepLines),
      notes: notes.join('\n'),
      yieldCount: yieldCount,
      yieldUnit: yieldUnit,
      minutes: _minutes(),
      unassigned: unassigned,
    );
  }

  // ----- Titel -----------------------------------------------------------

  /// Sucht den Titel in der ersten Zeile mit Inhalt; liefert den Index der
  /// ersten noch nicht verarbeiteten Zeile.
  int _readTitle() {
    var index = 0;
    while (index < lines.length && lines[index] == null) {
      index++;
    }
    if (index >= lines.length) return index;
    final first = lines[index]!;
    if (!_isTitleCandidate(first)) return index;
    title = _stripColon(first.text);
    index++;
    // Zweizeilige Titel: „Cremige Kürbissuppe“ + „mit Ingwer“.
    if (index < lines.length) {
      final next = lines[index];
      if (next != null &&
          next.number == null &&
          !next.marked &&
          _words(next.text).length <= 4 &&
          RegExp(r'^(?:mit|und|&|auf|in|im|an|aus|vom|nach|nach Art)\s')
              .hasMatch(next.text) &&
          !_Classify.isIngredient(next.text) &&
          !_Classify.isQuantityStart(next.text)) {
        title = '$title ${_stripColon(next.text)}';
        index++;
      }
    }
    return index;
  }

  bool _isTitleCandidate(_Line line) {
    final text = line.text;
    if (line.number != null || text.isEmpty) return false;
    if (_Meta.isMeta(text) || _Headings.of(text) != null) return false;
    if (_Classify.isIngredient(text)) return false;
    if (text.endsWith('.') && !text.endsWith('…')) return false;
    return text.length <= 80 && _words(text).length <= 12;
  }

  // ----- Zeilen ----------------------------------------------------------

  void _paragraph() {
    ingredientOpen = false;
    noteOpen = false;
    if (section == _Section.steps) stepLines.add(null);
  }

  void _handle(_Line line) {
    final text = line.text;
    final heading = line.number == null ? _Headings.of(text) : null;
    // „Zubereitung: 30 Min.“ ist eine Zeitangabe, „Zubereitung (ca. 30
    // Min.)“ und „Zutaten für 4 Personen“ sind Überschriften mit Angabe.
    final timeAfterColon =
        heading != null &&
        heading.rest.isNotEmpty &&
        _Meta.timesOf(text, allowPlain: false) != null;
    if (heading != null && !timeAfterColon) {
      if (heading.rest.isEmpty) _readMeta(text);
      section = heading.section;
      ingredientOpen = false;
      noteOpen = false;
      if (heading.rest.isNotEmpty) _handle(_Line(heading.rest));
      return;
    }
    // Angaben wie Zeit, „Ergibt“, Schwierigkeit oder Nährwerte.
    if (line.number == null && _readMeta(text)) return;

    switch (section) {
      case _Section.prelude:
        _prelude(line);
      case _Section.ingredients:
        _ingredient(line);
      case _Section.steps:
        _step(line);
      case _Section.notes:
        _note(text);
    }
  }

  /// Wertet Metaangaben aus; `true`, wenn die Zeile damit erledigt ist.
  bool _readMeta(String text) {
    final yieldMatch = _Meta.yieldOf(text);
    final timeMatches = _Meta.timesOf(
      text.replaceAll(RegExp('[()]'), ' '),
      allowPlain: section != _Section.steps,
    );
    final other = _Meta.isOtherMeta(text);
    if (yieldMatch == null && timeMatches == null && !other) return false;
    if (yieldMatch != null && yieldCount == null) {
      yieldCount = yieldMatch.count;
      yieldUnit = yieldMatch.unit;
    }
    if (timeMatches != null) {
      for (final MapEntry(:key, :value) in timeMatches.entries) {
        times.putIfAbsent(key, () => value);
      }
    }
    if (other) notes.add(text);
    // „Für 4 Portionen:“ eröffnet bei Social-Media-Texten die Zutaten.
    if (yieldMatch != null && section == _Section.prelude) {
      section = _Section.ingredients;
    }
    ingredientOpen = false;
    return true;
  }

  void _prelude(_Line line) {
    final text = line.text;
    if (_Classify.isIngredient(text) || _Headings.isGroupTitle(text)) {
      section = _Section.ingredients;
      _ingredient(line);
      return;
    }
    if (line.number != null) {
      section = _Section.steps;
      _step(line);
      return;
    }
    // Einleitende Sätze werden Notiz, kurze Schlagworte sind unsicher.
    if (_Classify.isSentence(text)) {
      _note(text);
    } else {
      unassigned.add(text);
    }
  }

  void _ingredient(_Line line) {
    final text = line.text;
    if (!hasStepsHeading &&
        line.number != null &&
        !_Classify.isIngredient(text)) {
      section = _Section.steps;
      _step(line);
      return;
    }
    if (line.number == null &&
        (_Headings.isGroupTitle(text) || _Headings.isGroupWord(text))) {
      ingredients.add(IngredientEntry.heading(_stripColon(text)));
      ingredientOpen = false;
      return;
    }
    if (ingredientOpen &&
        !line.marked &&
        line.number == null &&
        _Classify.isContinuation(text, lastIngredientRaw)) {
      lastIngredientRaw = '$lastIngredientRaw $text';
      ingredients
        ..removeLast()
        ..add(
          IngredientEntry.item(_Classify.ingredientText(lastIngredientRaw)),
        );
      return;
    }
    if (!hasStepsHeading &&
        !_Classify.isIngredient(text) &&
        _Classify.isStepLike(text)) {
      // Zubereitung ohne Überschrift direkt nach den Zutaten.
      section = _Section.steps;
      ingredientOpen = false;
      _step(line);
      return;
    }
    if (RegExp(r'^\d{1,4}$').hasMatch(text)) return; // Seitenzahl
    // Schlagworte wie „vegetarisch“ ohne Menge und ohne Hauptwort.
    if (!_Classify.isIngredient(text) &&
        !RegExp(r'[\p{Lu}\d]', unicode: true).hasMatch(text)) {
      unassigned.add(text);
      ingredientOpen = false;
      return;
    }
    ingredients.add(IngredientEntry.item(_Classify.ingredientText(text)));
    lastIngredientRaw = text;
    ingredientOpen = true;
  }

  void _step(_Line line) {
    // Seitenzahlen; einzelne Ziffern sind dagegen oft große Schrittnummern.
    if (line.number == null && RegExp(r'^\d{3,4}$').hasMatch(line.text)) {
      return;
    }
    if (line.number == null && RegExp(r'^\d{1,2}$').hasMatch(line.text)) {
      stepLines.add(_Line('', number: int.parse(line.text)));
      return;
    }
    stepLines.add(line);
  }

  void _note(String text) {
    if (noteOpen && notes.isNotEmpty && !_Classify.endsSentence(notes.last)) {
      notes.last = '${notes.last} $text';
    } else {
      notes.add(text);
    }
    noteOpen = true;
  }

  // ----- Ergebnis --------------------------------------------------------

  /// Zwischenüberschriften ohne folgende Zutat entfallen.
  static List<IngredientEntry> _trimHeadings(List<IngredientEntry> entries) {
    final result = <IngredientEntry>[];
    for (final (index, entry) in entries.indexed) {
      final next = index + 1 < entries.length ? entries[index + 1] : null;
      if (entry.isHeading && (next == null || next.isHeading)) continue;
      result.add(entry);
    }
    return result;
  }

  /// Setzt Schritte zusammen. Gibt es mindestens zwei Schrittnummern,
  /// beginnt ein neuer Schritt nur bei einer Nummer (Zeilenumbrüche im Bild
  /// sind keine Schrittgrenzen). Sonst beginnt ein neuer Schritt nach einem
  /// Absatz, bei einem Aufzählungszeichen oder nach einem Satzende.
  static List<String> _assembleSteps(List<_Line?> lines) {
    final numbered =
        lines.where((line) => line != null && line.number != null).length >= 2;
    final steps = <String>[];
    var open = false;
    for (final line in lines) {
      if (line == null) {
        if (!numbered) open = false;
        continue;
      }
      final startsNew = numbered
          ? line.number != null || steps.isEmpty
          : !open || line.marked || line.number != null;
      if (startsNew) {
        steps.add(line.text);
      } else {
        steps.last = steps.last.isEmpty
            ? line.text
            : '${steps.last} ${line.text}';
      }
      open = numbered || !_Classify.endsSentence(line.text);
      if (!numbered && line.text.isEmpty) open = true;
    }
    return [
      for (final step in steps)
        if (step.trim().isNotEmpty) step.replaceAll(RegExp(r'\s+'), ' ').trim(),
    ];
  }

  /// Gesamtzeit vor Zubereitungszeit vor der Summe der Teilzeiten.
  int? _minutes() {
    for (final key in const ['gesamt', 'zubereitung', 'plain']) {
      final value = times[key];
      if (value != null && value > 0) return value;
    }
    final parts = [
      for (final key in const ['arbeit', 'vorbereitung', 'kochen', 'backen'])
        ?times[key],
    ];
    if (parts.isEmpty) return null;
    final sum = parts.reduce((a, b) => a + b);
    return sum > 0 ? sum : null;
  }
}

// -------------------------------------------------------------------------
// Überschriften
// -------------------------------------------------------------------------

abstract final class _Headings {
  static final RegExp _ingredients = RegExp(
    r'^(?:die |unsere |meine )?(?:zutaten(?:liste)?|einkaufsliste|'
    r'du brauchst|ihr braucht|das brauchst du|das braucht ihr|'
    r'was du brauchst|was ihr braucht|man braucht|benötigt wird)\b',
    caseSensitive: false,
  );
  static final RegExp _steps = RegExp(
    r'^(?:zubereitung|zubereitungsschritte|arbeitsschritte|anleitung|'
    r'schritte|und so geht.?s|so geht.?s|so geht es|und so geht es|'
    r'so wird.?s gemacht|und so wird.?s gemacht|los geht.?s|methode)\b',
    caseSensitive: false,
  );
  static final RegExp _notes = RegExp(
    r'^(?:mein |unser )?(?:tipps?|hinweise?|notizen?|anmerkung(?:en)?|'
    r'variante(?:n)?|serviervorschlag|dazu passt)\b',
    caseSensitive: false,
  );

  /// Abschnitt und Resttext hinter einem Doppelpunkt („Tipp: Statt …“),
  /// oder `null`, wenn die Zeile keine Überschrift ist.
  static ({_Section section, String rest})? of(String text) {
    final colon = text.indexOf(':');
    final head = (colon >= 0 ? text.substring(0, colon) : text)
        .replaceAll(RegExp(r'\([^)]*\)'), '')
        .trim();
    final rest = colon >= 0 ? text.substring(colon + 1).trim() : '';
    for (final (pattern, section, maxWords) in [
      (_ingredients, _Section.ingredients, 6),
      (_steps, _Section.steps, 4),
      (_notes, _Section.notes, 3),
    ]) {
      final match = pattern.firstMatch(head);
      if (match == null) continue;
      // „Zutaten für 4 Personen“ ja, „Zubereitung im Backofen …“ als Satz
      // nicht.
      if (_words(head).length > maxWords) continue;
      if (section != _Section.notes && rest.isNotEmpty) {
        // „Zutaten: 200 g Mehl, …“ – der Rest wird normal verarbeitet.
        return (section: section, rest: rest);
      }
      if (colon < 0 &&
          head.length > match.end + 1 &&
          section == _Section.notes) {
        // „Tipp Statt Sahne …“ ohne Doppelpunkt ist keine Überschrift.
        if (_words(head).length > 2) continue;
      }
      return (section: section, rest: rest);
    }
    return null;
  }

  static final RegExp _groupWords = RegExp(
    r'^(?:\p{Lu}\p{Ll}+\s)?(?:Teig|Boden|Mürbeteig|Hefeteig|Rührteig|Füllung|'
    r'Belag|Creme|Soße|Sauce|Dressing|Marinade|Glasur|Guss|Streusel|Topping|'
    r'Deko|Dekoration|Garnitur|Frosting|Dip|Beilage|Gewürzmischung)$',
    unicode: true,
  );

  /// Typische Bezeichnung eines Rezeptteils ohne Doppelpunkt („Boden“,
  /// „Füllung“, „Würzige Marinade“).
  static bool isGroupWord(String text) => _groupWords.hasMatch(text.trim());

  /// Zwischenüberschrift in den Zutaten: „Für den Teig:“, „Teig:“,
  /// „FÜLLUNG“ oder „Außerdem“.
  static bool isGroupTitle(String text) {
    if (RegExp(r'\d').hasMatch(text)) return false;
    final words = _words(text);
    if (words.isEmpty || words.length > 6) return false;
    if (text.endsWith(':')) return true;
    if (RegExp(
      r'^(?:für (?:den|die|das|eine?n?)\b|außerdem$|zum (?:servieren|garnieren|bestreuen)$|zusätzlich$)',
      caseSensitive: false,
    ).hasMatch(text)) {
      return true;
    }
    // Großbuchstaben wie in Kochbüchern („TEIG“, „FÜR DIE FÜLLUNG“).
    return text.length >= 4 &&
        text == text.toUpperCase() &&
        RegExp(r'\p{Lu}{3}', unicode: true).hasMatch(text);
  }
}

// -------------------------------------------------------------------------
// Metaangaben: Zeit, „Ergibt“, sonstige Angaben
// -------------------------------------------------------------------------

abstract final class _Meta {
  static const Map<String, int> _numberWords = {
    'ein': 1,
    'eine': 1,
    'einen': 1,
    'einem': 1,
    'zwei': 2,
    'drei': 3,
    'vier': 4,
    'fünf': 5,
    'sechs': 6,
    'sieben': 7,
    'acht': 8,
    'neun': 9,
    'zehn': 10,
    'elf': 11,
    'zwölf': 12,
  };

  static const String _countPattern =
      r'(\d{1,3}|ein|eine|einen|einem|zwei|drei|vier|fünf|sechs|sieben|acht|'
      r'neun|zehn|elf|zwölf)';

  static const String _yieldUnits =
      r'(personen|person|pers\.?|portionen|portion|port\.?|servings?|'
      r'stück|stk\.?|muffins?|kekse|plätzchen|brötchen|waffeln|pfannkuchen|'
      r'cookies|kugeln|riegel|kuchen|torten?|tarte|springform|'
      r'brote?|laib|laibe|bleche?|backblech)';

  static final RegExp _yieldForward = RegExp(
    '(?:^|(?<=[\\s|:]))(für|ergibt|reicht für|menge)?\\s*'
    '(?:ca\\.|etwa|circa)?\\s*'
    '$_countPattern(?:\\s*[-–]\\s*\\d{1,3})?\\s*$_yieldUnits'
    '(?=\$|[\\s:.,;)!|])',
    caseSensitive: false,
  );
  static final RegExp _yieldLabeled = RegExp(
    '^(portionen|personen|ergibt|menge|anzahl|stück)\\s*[:\\-–]\\s*'
    '(?:ca\\.\\s*)?(\\d{1,3})(?:\\s*$_yieldUnits)?',
    caseSensitive: false,
  );

  /// „Für 4 Personen“, „Ergibt 12 Stück“, „Portionen: 4“, „Für eine
  /// Springform“. Nur kurze Zeilen zählen, damit Schritte wie „Den Teig in
  /// 12 Stücke teilen“ unberührt bleiben.
  static ({int count, YieldUnit unit})? yieldOf(String text) {
    final clean = text.replaceAll(RegExp(r'\([^)]*\)'), ' ').trim();
    final labeled = _yieldLabeled.firstMatch(clean);
    if (labeled != null) {
      final label = labeled[1]!.toLowerCase();
      final count = int.parse(labeled[2]!);
      if (count <= 0) return null;
      final unitWord = labeled[3];
      return (
        count: count,
        unit: unitWord != null
            ? _yieldUnit(unitWord.toLowerCase())
            : label == 'stück'
            ? YieldUnit.pieces
            : YieldUnit.portions,
      );
    }
    final match = _yieldForward.firstMatch(clean);
    if (match == null) return null;
    final unit = _yieldUnit(match[3]!.toLowerCase());
    final restWords = _words(clean.replaceRange(match.start, match.end, ' '))
        .where((word) => !RegExp(r'^[:|,.\-–]+$').hasMatch(word))
        .toList();
    // „1 Stück Ingwer“ ist eine Zutat: Ohne „für“ oder „ergibt“ zählt nur
    // eine Zeile, die allein aus der Angabe besteht („12 Stück“), oder
    // eine Angabe in Portionen. Neben einer Zeitangabe ist mehr erlaubt
    // („Zeit: 30 Min. | 4 Portionen“).
    final hasTime = timesOf(clean, allowPlain: false) != null;
    final introduced = match[1] != null || unit == YieldUnit.portions;
    if (!hasTime && restWords.isNotEmpty && !introduced) return null;
    if (!hasTime && restWords.length > 2) return null;
    final countText = match[2]!.toLowerCase();
    final count = int.tryParse(countText) ?? _numberWords[countText];
    if (count == null || count <= 0) return null;
    return (count: count, unit: unit);
  }

  static YieldUnit _yieldUnit(String word) {
    if (RegExp(r'^(kuchen|torten?|tarte|springform)$').hasMatch(word)) {
      return YieldUnit.cakes;
    }
    if (RegExp(r'^(brote?|laib|laibe)$').hasMatch(word)) {
      return YieldUnit.bread;
    }
    if (RegExp(r'^(bleche?|backblech)$').hasMatch(word)) return YieldUnit.tray;
    if (RegExp(
      r'^(personen|person|pers\.?|portionen|portion|port\.?|servings?)$',
    ).hasMatch(word)) {
      return YieldUnit.portions;
    }
    return YieldUnit.pieces;
  }

  static const String _duration =
      r'(\d+(?:[.,]\d+)?\s*[½¼¾]?|[½¼¾])\s*(?:[-–]\s*(\d+(?:[.,]\d+)?)\s*)?'
      r'(std\.?|stdn\.?|stunden?|h|min\.?|minuten|mins?)(?![a-zäöü])'
      r'(?:\s*(?:und\s*)?(\d+)\s*(?:min\.?|minuten|mins?)(?![a-zäöü]))?';

  static final RegExp _labeledTime = RegExp(
    r'(gesamtzeit|gesamt|zubereitungszeit|zubereitung|arbeitszeit|'
    r'vorbereitungszeit|vorbereitung|kochzeit|backzeit|garzeit|ruhezeit|'
    r'gehzeit|wartezeit|kühlzeit|zeit|dauer|aktiv|passiv)\s*[:\-–]?\s*'
    r'(?:ca\.?\s*|etwa\s*|circa\s*|rund\s*)?'
    '$_duration',
    caseSensitive: false,
  );
  static final RegExp _plainTime = RegExp(
    '^(?:ca\\.?\\s*|etwa\\s*|circa\\s*)?$_duration\\s*\$',
    caseSensitive: false,
  );

  /// Zeitangaben einer Zeile nach Art („gesamt“, „zubereitung“, „arbeit“,
  /// „backen“ …) in Minuten, oder `null`, wenn die Zeile keine Zeitzeile
  /// ist. [allowPlain] erlaubt Zeilen nur mit Dauer („30 Min.“).
  static Map<String, int>? timesOf(String text, {required bool allowPlain}) {
    final clean = text.trim();
    final plain = _plainTime.firstMatch(clean);
    if (plain != null) {
      if (!allowPlain) return null;
      final minutes = _minutesOf(plain, 1);
      return minutes == null ? null : {'plain': minutes};
    }
    final matches = _labeledTime.allMatches(clean).toList();
    if (matches.isEmpty) return null;
    // Nur Zeilen, die mit einer Zeitangabe beginnen („Backzeit: 40 Min.“),
    // nicht Schritte wie „In der Backzeit …“.
    final start = clean.substring(0, matches.first.start).trim();
    if (start.isNotEmpty && !RegExp(r'^[|·•\-–]*$').hasMatch(start)) {
      return null;
    }
    final result = <String, int>{};
    for (final match in matches) {
      final minutes = _minutesOf(match, 2);
      if (minutes == null) continue;
      result.putIfAbsent(_timeKind(match[1]!.toLowerCase()), () => minutes);
    }
    return result.isEmpty ? null : result;
  }

  static String _timeKind(String label) => switch (label) {
    'gesamtzeit' || 'gesamt' => 'gesamt',
    'zubereitungszeit' || 'zubereitung' || 'zeit' || 'dauer' => 'zubereitung',
    'arbeitszeit' || 'aktiv' => 'arbeit',
    'vorbereitungszeit' || 'vorbereitung' => 'vorbereitung',
    'kochzeit' || 'garzeit' => 'kochen',
    'backzeit' => 'backen',
    _ => 'pause',
  };

  /// Minuten aus einer Dauer ab Gruppe [first]: Wert, Obergrenze einer
  /// Spanne, Einheit, Minuten nach Stunden.
  static int? _minutesOf(RegExpMatch match, int first) {
    final lower = Quantities.parseNumber(match[first]!.replaceAll(' ', ''));
    final upperText = match[first + 1];
    final value = upperText == null
        ? lower
        : Quantities.parseNumber(upperText) ?? lower;
    if (value == null) return null;
    final unit = match[first + 2]!.toLowerCase();
    final isHours = unit.startsWith('st') || unit == 'h';
    final extra = int.tryParse(match[first + 3] ?? '') ?? 0;
    final minutes = (isHours ? value * 60 : value).round() + extra;
    return minutes > 0 && minutes < 100000 ? minutes : null;
  }

  static final RegExp _other = RegExp(
    r'^(?:schwierigkeit(?:sgrad)?|level|kalorien|nährwerte?|brennwert|'
    r'pro portion|pro stück|eiweiß|kohlenhydrate|fett|kcal|\d+\s*kcal)\b',
    caseSensitive: false,
  );

  /// Schwierigkeit und Nährwerte; sie werden Notiz.
  static bool isOtherMeta(String text) => _other.hasMatch(text.trim());

  /// Zeit- oder „Ergibt“-Zeile (für die Titelsuche).
  static bool isMeta(String text) =>
      yieldOf(text) != null ||
      timesOf(text, allowPlain: true) != null ||
      isOtherMeta(text);
}

// -------------------------------------------------------------------------
// Einordnen einzelner Zeilen
// -------------------------------------------------------------------------

abstract final class _Classify {
  static const String _unitWords =
      r'(?:g|gr\.?|gramm|kg|kilo|mg|ml|l|ltr\.?|liter|el|tl|'
      r'prisen?|msp\.?|stück|stk\.?|zehen?|bund|becher|dosen?|gläser|glas|'
      r'packungen?|pck\.?|pkg\.?|päckchen|flaschen?|beutel|scheiben?)';

  // „Mehl 250 g“, „Butter: 125 g“, „Zucker – 100g“.
  static final RegExp _trailingAmount = RegExp(
    '^([^\\d]{2,40}?)\\s*[:,\\-–]?\\s*'
    '((?:\\d+(?:[.,]\\d+)?|\\d*\\s*[½¼¾⅓⅔])(?:\\s*[-–]\\s*\\d+(?:[.,]\\d+)?)?)'
    '\\s*($_unitWords)\\.?\$',
    caseSensitive: false,
  );

  // Groß- und Kleinschreibung zählt: Das Hauptwort nach dem Zahlwort
  // beginnt groß („zwei Zwiebeln“, „eine große Dose“).
  static final RegExp _quantityStart = RegExp(
    r'^(?:etwas|einige|ein paar|ein bisschen|eine? [Hh]andvoll|n\.\s?[Bb]\.?|'
    r'nach (?:[Bb]elieben|[Gg]eschmack|[Bb]edarf)|evtl\.?|eventuell|optional|'
    r'ca\.|circa|etwa|'
    r'(?:ein|eine|einen|zwei|drei|vier|fünf|sechs|sieben|acht|neun|zehn|'
    r'zwölf|halbe?n?|1/2)\s+(?:\p{Ll}+\s+)?\p{Lu})',
    unicode: true,
  );

  static final RegExp _seasoning = RegExp(
    r'^(?:salz|pfeffer|zucker|öl|olivenöl|butter|mehl)\b.*'
    r'(?:pfeffer|salz|belieben|geschmack|bedarf|bestreuen|braten|anbraten|'
    r'einfetten|garnieren|bestäuben|servieren|form)\b',
    caseSensitive: false,
  );

  // Wörter nach einer Zahl, die keine Zutat einleiten („180 Grad“, „3 Min.“).
  static final RegExp _notIngredientAfterNumber = RegExp(
    r'^(?:grad|°|min\.?|minuten|mins?|std\.?|stunden?|sek\.?|sekunden|'
    r'stufe|cm|mm|%|x\b|mal\b|tage?n?\b|wochen?)',
    caseSensitive: false,
  );

  /// Beginnt mit einer unbestimmten Menge wie „etwas“, „eine Prise“ oder
  /// „zwei Zwiebeln“.
  static bool isQuantityStart(String text) =>
      text.isNotEmpty &&
      _quantityStart.hasMatch(text[0].toLowerCase() + text.substring(1));

  /// Sieht wie eine Zutatenzeile aus.
  static bool isIngredient(String text) {
    final clean = text.trim();
    if (clean.isEmpty || clean.length > 90) return false;
    if (_trailingAmount.hasMatch(clean)) return true;
    final line = Quantities.parseLine(clean);
    if (line.amount != null) {
      final name = line.name.trim();
      if (name.isEmpty || _notIngredientAfterNumber.hasMatch(name)) {
        return false;
      }
      final words = _words(name);
      if (line.unit != null) return words.length <= 8 && !_isLongSentence(name);
      // Ohne Einheit: kurzer Name mit einem Hauptwort („2 große Zwiebeln“).
      return words.length <= 5 &&
          !endsSentence(clean) &&
          RegExp(r'\p{Lu}', unicode: true).hasMatch(name);
    }
    if (_words(clean).length > 10 || endsSentence(clean)) return false;
    return isQuantityStart(clean) ||
        _seasoning.hasMatch(clean) ||
        Quantities.isToTaste(clean);
  }

  static bool _isLongSentence(String text) =>
      _words(text).length >= 6 && endsSentence(text);

  /// Ein Satz: mindestens fünf Wörter oder ein Satzzeichen am Ende.
  static bool isSentence(String text) =>
      _words(text).length >= 5 ||
      (endsSentence(text) && _words(text).length >= 3);

  /// Typische Schrittzeile: längerer Satz ohne Mengenangabe am Anfang.
  static bool isStepLike(String text) {
    final words = _words(text);
    return words.length >= 6 || (endsSentence(text) && words.length >= 3);
  }

  static bool endsSentence(String text) =>
      RegExp(r'[.!?…]["“”»)]?$').hasMatch(text.trim());

  /// Fortsetzung einer umbrochenen Zutat („in Scheiben geschnitten“ nach
  /// „200 g Champignons,“): klein geschrieben, ohne eigene Menge und
  /// entweder nach einer offen endenden Zeile oder ein typischer Zusatz.
  /// „frische Petersilie“ bleibt eine eigene Zutat.
  static bool isContinuation(String text, String previous) {
    if (!RegExp(r'^(?:\p{Ll}|\()', unicode: true).hasMatch(text)) return false;
    if (isQuantityStart(text) || Quantities.parseLine(text).amount != null) {
      return false;
    }
    if (_words(text).length > 6) return false;
    if (text.startsWith('(')) return true;
    final openEnd = RegExp(r'(?:[,(\-–/]|\bund|\boder|\bzum|\bzur|\bfür)$')
        .hasMatch(previous.trim());
    return openEnd || _preparationNote.hasMatch(text);
  }

  // Typische Zusätze einer Zutat in der nächsten Zeile („gehackt“, „in
  // Scheiben geschnitten“, „ohne Stiel“); „vegetarisch“ gehört nicht dazu.
  static final RegExp _preparationNote = RegExp(
    r'^(?:ge\p{L}+(?:t|en)\b|in |im |fein|grob|klein|zum |zur |für |nach |ohne |'
    r'mit |oder |und |bzw|sowie|alternativ|z\.\s?b\.|aus |vom |von |etwa |ca\.)',
    unicode: true,
  );

  /// Zutatenzeile für den Editor: „Mehl 250 g“ wird „250 g Mehl“, damit
  /// die Menge beim Umrechnen erkannt wird.
  static String ingredientText(String text) {
    final clean = text
        .replaceAll(RegExp(r'[,;]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final trailing = _trailingAmount.firstMatch(clean);
    if (trailing != null) {
      final name = trailing[1]!.trim();
      final unit = trailing[3]!;
      if (Units.normalize(unit) != null) {
        return '${trailing[2]!.trim()} $unit $name';
      }
    }
    return clean;
  }
}

List<String> _words(String text) =>
    text.trim().split(RegExp(r'\s+')).where((word) => word.isNotEmpty).toList();

String _stripColon(String text) =>
    text.replaceAll(RegExp(r'\s*:\s*$'), '').trim();
