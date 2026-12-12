/// Lesereihenfolge für erkannten Text aus Fotos und Screenshots.
///
/// Die Texterkennung (iOS: Vision, siehe
/// `ios/Runner/TextRecognitionChannel.swift`) liefert einzelne Zeilen mit
/// ihrer Lage auf dem Bild, aber ohne verlässliche Reihenfolge. Hier wird
/// daraus Text in Lesereihenfolge: zweispaltige Kochbuchseiten links vor
/// rechts, Tabellenzeilen („250 g“ … „Mehl“) zusammen, größere Abstände als
/// Leerzeile (Absatz). Eingerückte Folgezeilen einer umbrochenen Zutat
/// (hängender Einzug) werden an ihre Zeile angehängt, weil diese Lage nur
/// hier bekannt ist.
library;

import 'dart:math' as math;

import 'line_breaks.dart';
import 'recipe_language.dart';

/// Eine erkannte Textzeile mit normierter Lage auf dem Bild.
///
/// Alle Werte liegen zwischen 0 und 1 (Anteil an Bildbreite bzw. -höhe), der
/// Ursprung ist **oben links**. Vision rechnet mit Ursprung unten links; die
/// Umrechnung macht bereits die iOS-Seite.
class RecognizedLine {
  const RecognizedLine(
    this.text, {
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  /// Zeile aus der Antwort des Plattformkanals
  /// (`{text, x, y, width, height}`). Fehlende Werte gelten als 0.
  factory RecognizedLine.fromMap(Map<Object?, Object?> map) {
    double value(String key) {
      final raw = map[key];
      final number = raw is num ? raw.toDouble() : 0.0;
      return number.isFinite ? number.clamp(0.0, 1.0) : 0.0;
    }

    return RecognizedLine(
      map['text'] as String? ?? '',
      left: value('x'),
      top: value('y'),
      width: value('width'),
      height: value('height'),
    );
  }

  final String text;
  final double left;
  final double top;
  final double width;
  final double height;

  double get right => left + width;
  double get bottom => top + height;
  double get centerY => top + height / 2;
}

abstract final class TextLayout {
  /// Mindestanzahl Zeilen je Spalte, damit zwei Spalten angenommen werden.
  static const int _minColumnLines = 3;

  /// Eine Spalte muss mindestens eine so breite Zeile haben. Schmale
  /// „Spalten“ sind Tabellen (Menge | Zutat) und werden zeilenweise gelesen.
  static const double _minColumnWidth = 0.18;

  /// Höchstens dieser Anteil der Zeilen neben den Spalten darf die
  /// Spaltengrenze überdecken. Zeilen über oder unter den Spalten (Titel,
  /// Einleitung) zählen nicht mit.
  static const double _maxSpanningShare = 0.2;

  /// Text aller Seiten in Lesereihenfolge; Seiten sind durch eine Leerzeile
  /// getrennt.
  static String joinPages(List<List<RecognizedLine>> pages) => [
    for (final page in pages)
      if (order(page) case final lines when lines.isNotEmpty) lines.join('\n'),
  ].join('\n\n');

  /// Zeilen einer Seite in Lesereihenfolge. Größere Abstände zwischen zwei
  /// Zeilen sowie Spalten- und Blockwechsel ergeben eine leere Zeile.
  static List<String> order(List<RecognizedLine> page) {
    final lines = [
      for (final line in page)
        if (line.text.trim().isNotEmpty) line,
    ];
    if (lines.isEmpty) return const [];
    final text = lines.map((line) => line.text).join('\n');
    final reader = _ColumnReader(
      english: RecipeLanguages.detect(text) == RecipeLanguage.english,
      context: text,
    );
    final split = _columnSplit(lines);
    if (split == null) return reader.read(lines);

    // Zeilen über beide Spalten (z. B. Titel, Einleitung) teilen die Seite
    // in Blöcke; innerhalb eines Blocks kommt die linke Spalte vor der
    // rechten. Aufeinanderfolgende Zeilen über beide Spalten werden wie
    // eine Spalte gelesen, damit Absätze zusammenbleiben.
    final spanning = lines.where((line) => _crosses(line, split)).toList()
      ..sort((a, b) => a.top.compareTo(b.top));
    final blocks = List.generate(
      spanning.length + 1,
      (_) => (left: <RecognizedLine>[], right: <RecognizedLine>[]),
    );
    for (final line in lines) {
      if (_crosses(line, split)) continue;
      final block = spanning
          .where((span) => span.centerY < line.centerY)
          .length;
      (line.right <= split ? blocks[block].left : blocks[block].right).add(
        line,
      );
    }
    final result = <String>[];
    void addParagraph(List<String> paragraph) {
      if (paragraph.isEmpty) return;
      if (result.isNotEmpty && result.last.isNotEmpty) result.add('');
      result.addAll(paragraph);
    }

    final pendingSpan = <RecognizedLine>[];
    for (final (index, block) in blocks.indexed) {
      if (block.left.isNotEmpty || block.right.isNotEmpty) {
        addParagraph(reader.read(pendingSpan));
        pendingSpan.clear();
      }
      addParagraph(reader.read(block.left));
      addParagraph(reader.read(block.right));
      if (index < spanning.length) pendingSpan.add(spanning[index]);
    }
    addParagraph(reader.read(pendingSpan));
    return result;
  }

  static bool _crosses(RecognizedLine line, double split) =>
      line.left < split - 0.005 && line.right > split + 0.005;

  /// Senkrechte Trennlinie zwischen zwei Spalten oder `null` für eine
  /// einspaltige Seite.
  static double? _columnSplit(List<RecognizedLine> lines) {
    if (lines.length < _minColumnLines * 2) return null;
    var fewestCrossing = lines.length;
    final candidates = <double>[];
    for (var step = 25; step <= 75; step++) {
      final split = step / 100;
      final left = lines.where((line) => line.right <= split).toList();
      final right = lines.where((line) => line.left >= split).toList();
      if (left.length < _minColumnLines || right.length < _minColumnLines) {
        continue;
      }
      if (_widest(left) < _minColumnWidth || _widest(right) < _minColumnWidth) {
        continue;
      }
      final band = _overlap(left, right);
      if (band == null) continue;
      // Zeilen über die Spaltengrenze auf Höhe der Spalten sprechen gegen
      // zwei Spalten.
      final crossing = lines
          .where(
            (line) =>
                _crosses(line, split) &&
                line.centerY > band.top &&
                line.centerY < band.bottom,
          )
          .length;
      final beside = lines
          .where(
            (line) => line.centerY > band.top && line.centerY < band.bottom,
          )
          .length;
      if (crossing > beside * _maxSpanningShare) continue;
      if (crossing < fewestCrossing) {
        fewestCrossing = crossing;
        candidates.clear();
      }
      if (crossing == fewestCrossing) candidates.add(split);
    }
    if (candidates.isEmpty) return null;
    // Mitte der Lücke zwischen den Spalten.
    return candidates[candidates.length ~/ 2];
  }

  static double _widest(List<RecognizedLine> lines) =>
      lines.map((line) => line.width).reduce(math.max);

  /// Gemeinsamer Höhenbereich beider Spalten, wenn sie überwiegend auf
  /// derselben Höhe der Seite stehen; sonst `null`.
  static ({double top, double bottom})? _overlap(
    List<RecognizedLine> left,
    List<RecognizedLine> right,
  ) {
    double top(List<RecognizedLine> lines) =>
        lines.map((line) => line.top).reduce(math.min);
    double bottom(List<RecognizedLine> lines) =>
        lines.map((line) => line.bottom).reduce(math.max);
    final bandTop = math.max(top(left), top(right));
    final bandBottom = math.min(bottom(left), bottom(right));
    final shorter = math.min(
      bottom(left) - top(left),
      bottom(right) - top(right),
    );
    if (shorter <= 0 || bandBottom - bandTop < shorter * 0.5) return null;
    return (top: bandTop, bottom: bandBottom);
  }
}

/// Eine gelesene Zeile einer Spalte; Teile auf derselben Höhe sind von
/// links nach rechts verbunden.
class _Row {
  _Row(List<RecognizedLine> parts)
    : text = parts.map((line) => line.text.trim()).join(' '),
      left = parts.map((line) => line.left).reduce(math.min),
      right = parts.map((line) => line.right).reduce(math.max),
      top = parts.map((line) => line.top).reduce(math.min),
      bottom = parts.map((line) => line.bottom).reduce(math.max);

  final String text;
  final double left;
  final double right;
  final double top;
  final double bottom;

  double get height => bottom - top;
}

/// Liest eine Spalte von oben nach unten.
class _ColumnReader {
  _ColumnReader({required this.english, required this.context});

  /// Sprache der Seite für das Auflösen der Silbentrennung.
  final bool english;

  /// Gesamter Text der Seite (Schreibweisen für die Silbentrennung).
  final String context;

  /// Mindestens so viele Zeilen der Spalte müssen links bündig stehen,
  /// damit Einrückungen ausgewertet werden (nicht bei zentriertem Text).
  static const double _alignedShare = 0.5;

  /// Zeilen davor und danach, aus denen der linke Rand bestimmt wird.
  static const int _marginWindow = 4;

  /// Eine umbrochene Zeile reicht mindestens so weit in die Spaltenbreite.
  static const double _wrappedShare = 0.6;

  /// Eine Zeile, die mit einem Satzende vor diesem Anteil der
  /// Spaltenbreite aufhört, schließt in Fließtext einen Absatz ab.
  static const double _shortLineShare = 0.6;

  static final RegExp _itemStart = RegExp(
    r'^(?:[\d½⅓⅔¼¾⅛⅜⅝⅞]|[•·▪◦●■□☐✓✔➤►▶→‣⁃*+\-–—])',
  );
  static final RegExp _sentenceEnd = RegExp(r'[.!?…]["“”»)]?$');

  /// Teile derselben Zeile werden von links nach rechts verbunden; ein
  /// Abstand von mehr als etwa einer Zeilenhöhe ergibt einen Absatz,
  /// ebenso in Fließtext eine kurze Zeile mit Satzende. Eingerückte
  /// Folgezeilen einer umbrochenen Zeile (hängender Einzug) werden an diese
  /// angehängt.
  List<String> read(List<RecognizedLine> lines) {
    if (lines.isEmpty) return const [];
    final sorted = [...lines]..sort((a, b) => a.centerY.compareTo(b.centerY));
    final groups = <List<RecognizedLine>>[];
    for (final line in sorted) {
      final group = groups.lastOrNull;
      if (group != null && _sameRow(group, line)) {
        group.add(line);
      } else {
        groups.add([line]);
      }
    }
    final rows = [
      for (final group in groups)
        _Row(group..sort((a, b) => a.left.compareTo(b.left))),
    ];
    final heights = [for (final line in lines) line.height]..sort();
    final typicalHeight = heights[heights.length ~/ 2];
    final left = rows.map((row) => row.left).reduce(math.min);
    final width = rows.map((row) => row.right).reduce(math.max) - left;
    final indent = math.max(typicalHeight * 0.5, 0.004);
    // Linker Rand in der Umgebung jeder Zeile; bei schräg fotografierten
    // Seiten verschiebt er sich von oben nach unten.
    final margins = [
      for (var index = 0; index < rows.length; index++)
        rows
            .sublist(
              math.max(0, index - _marginWindow),
              math.min(rows.length, index + _marginWindow + 1),
            )
            .map((row) => row.left)
            .reduce(math.min),
    ];
    double offset(int index) => rows[index].left - margins[index];
    bool atMargin(int index) => offset(index) < indent;
    bool isIndented(int index) =>
        offset(index) >= indent && offset(index) <= width * 0.3;
    bool reaches(int index, double share) =>
        rows[index].right - margins[index] >= width * share;
    final aligned =
        [for (var index = 0; index < rows.length; index++) atMargin(index)]
            .where((value) => value)
            .length >=
        rows.length * _alignedShare;
    // Eingerückte Zeilen nach einer Zeile ohne Satzende: hängender Einzug
    // einer Liste; nach einem Satzende: erste Zeile eines Absatzes.
    final hanging = [
      for (var index = 1; index < rows.length; index++)
        isIndented(index) && !_sentenceEnd.hasMatch(rows[index - 1].text),
    ].any((value) => value);
    final prose =
        aligned &&
        !hanging &&
        rows.length >= 3 &&
        width > 0 &&
        _isProse([
          for (var index = 0; index < rows.length; index++)
            (text: rows[index].text, full: reaches(index, 0.85)),
        ]);

    final result = [rows.first.text];
    // Die aktuelle Ausgabezeile beginnt am linken Rand (Voraussetzung für
    // einen hängenden Einzug).
    var startsAtMargin = atMargin(0);
    for (var index = 1; index < rows.length; index++) {
      final row = rows[index];
      final previous = rows[index - 1];
      final gap = row.top - previous.bottom;
      final previousText = previous.text;
      final paragraph =
          (typicalHeight > 0 && gap > typicalHeight * 0.9) ||
          (prose &&
              _sentenceEnd.hasMatch(previousText) &&
              (isIndented(index) || !reaches(index - 1, _shortLineShare)));
      final sameSize =
          row.height <= previous.height * 1.25 &&
          previous.height <= row.height * 1.25;
      if (paragraph) {
        result
          ..add('')
          ..add(row.text);
        startsAtMargin = atMargin(index);
      } else if (aligned &&
          !prose &&
          isIndented(index) &&
          startsAtMargin &&
          sameSize &&
          reaches(index - 1, _wrappedShare) &&
          !_sentenceEnd.hasMatch(previousText) &&
          !previousText.endsWith(':') &&
          !_itemStart.hasMatch(row.text)) {
        // Hängender Einzug: Fortsetzung der vorigen Zeile.
        result.last = LineBreaks.join(
          result.last,
          row.text,
          english: english,
          context: context,
        );
      } else {
        result.add(row.text);
        startsAtMargin = atMargin(index);
      }
    }
    return result;
  }

  /// Fließtext: Die meisten Zeilen füllen die Spaltenbreite ([full]) und
  /// haben mehrere Wörter.
  static bool _isProse(List<({String text, bool full})> rows) {
    final full = rows.where((row) => row.full).length;
    final words = [
      for (final row in rows) row.text.split(RegExp(r'\s+')).length,
    ]..sort();
    return full >= rows.length * 0.6 && words[words.length ~/ 2] >= 6;
  }

  /// `true`, wenn [line] auf derselben Höhe wie die Zeile [row] steht.
  static bool _sameRow(List<RecognizedLine> row, RecognizedLine line) {
    final first = row.first;
    final tolerance = math.min(first.height, line.height) * 0.5;
    return (line.centerY - first.centerY).abs() <= tolerance;
  }
}
