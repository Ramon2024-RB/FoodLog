/// Lesereihenfolge für erkannten Text aus Fotos und Screenshots.
///
/// Die Texterkennung (iOS: Vision, siehe
/// `ios/Runner/TextRecognitionChannel.swift`) liefert einzelne Zeilen mit
/// ihrer Lage auf dem Bild, aber ohne verlässliche Reihenfolge. Hier wird
/// daraus Text in Lesereihenfolge: zweispaltige Kochbuchseiten links vor
/// rechts, Tabellenzeilen („250 g“ … „Mehl“) zusammen, größere Abstände als
/// Leerzeile (Absatz).
library;

import 'dart:math' as math;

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

  /// Höchstens dieser Anteil der Zeilen darf die Spaltengrenze überdecken
  /// (Titel oder Einleitung über beide Spalten).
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
    final split = _columnSplit(lines);
    if (split == null) return _readColumn(lines);

    // Zeilen über beide Spalten (z. B. Titel) teilen die Seite in Blöcke;
    // innerhalb eines Blocks kommt die linke Spalte vor der rechten.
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

    for (final (index, block) in blocks.indexed) {
      addParagraph(_readColumn(block.left));
      addParagraph(_readColumn(block.right));
      if (index < spanning.length) addParagraph([spanning[index].text.trim()]);
    }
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
      final crossing = lines.length - left.length - right.length;
      if (left.length < _minColumnLines || right.length < _minColumnLines) {
        continue;
      }
      if (crossing > lines.length * _maxSpanningShare) continue;
      if (_widest(left) < _minColumnWidth || _widest(right) < _minColumnWidth) {
        continue;
      }
      if (!_overlapVertically(left, right)) continue;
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

  /// Beide Spalten stehen überwiegend auf derselben Höhe der Seite.
  static bool _overlapVertically(
    List<RecognizedLine> left,
    List<RecognizedLine> right,
  ) {
    double top(List<RecognizedLine> lines) =>
        lines.map((line) => line.top).reduce(math.min);
    double bottom(List<RecognizedLine> lines) =>
        lines.map((line) => line.bottom).reduce(math.max);
    final overlap =
        math.min(bottom(left), bottom(right)) - math.max(top(left), top(right));
    final shorter = math.min(
      bottom(left) - top(left),
      bottom(right) - top(right),
    );
    return shorter > 0 && overlap >= shorter * 0.5;
  }

  /// Liest eine Spalte von oben nach unten. Teile derselben Zeile werden von
  /// links nach rechts verbunden; ein Abstand von mehr als etwa einer
  /// Zeilenhöhe ergibt einen Absatz.
  static List<String> _readColumn(List<RecognizedLine> lines) {
    if (lines.isEmpty) return const [];
    final sorted = [...lines]..sort((a, b) => a.centerY.compareTo(b.centerY));
    final rows = <List<RecognizedLine>>[];
    for (final line in sorted) {
      final row = rows.lastOrNull;
      if (row != null && _sameRow(row, line)) {
        row.add(line);
      } else {
        rows.add([line]);
      }
    }
    final heights = [for (final line in lines) line.height]..sort();
    final typicalHeight = heights[heights.length ~/ 2];
    final result = <String>[];
    double? previousBottom;
    for (final row in rows) {
      row.sort((a, b) => a.left.compareTo(b.left));
      final top = row.map((line) => line.top).reduce(math.min);
      if (previousBottom != null &&
          typicalHeight > 0 &&
          top - previousBottom > typicalHeight * 0.9) {
        result.add('');
      }
      result.add(row.map((line) => line.text.trim()).join(' '));
      previousBottom = row.map((line) => line.bottom).reduce(math.max);
    }
    return result;
  }

  /// `true`, wenn [line] auf derselben Höhe wie die Zeile [row] steht.
  static bool _sameRow(List<RecognizedLine> row, RecognizedLine line) {
    final first = row.first;
    final tolerance = math.min(first.height, line.height) * 0.5;
    return (line.centerY - first.centerY).abs() <= tolerance;
  }
}
