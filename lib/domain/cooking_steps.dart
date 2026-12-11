/// Hilfen für den Kochmodus: Zeitangaben im Schritttext als Timer erkennen,
/// Mengen hervorheben und die im Schritt genannten Zutaten finden.
library;

import 'ingredient_names.dart';
import 'quantity.dart';

/// Eine im Text gefundene Zeitangabe, z. B. „10 Minuten“.
class DetectedTimer {
  const DetectedTimer({
    required this.duration,
    required this.start,
    required this.end,
  });

  final Duration duration;

  /// Position der Angabe im Text.
  final int start;
  final int end;

  /// „10:00“ bzw. „1:30:00“.
  String get label => CookingSteps.formatDuration(duration);
}

/// Hervorzuhebender Textbereich (Menge oder Zeitangabe).
class TextRange {
  const TextRange(this.start, this.end);

  final int start;
  final int end;
}

abstract final class CookingSteps {
  /// Längster erkannter Timer: 24 Stunden.
  static const double maxTimerSeconds = 24 * 3600;

  static const Map<String, double> _wordNumbers = {
    'ein': 1,
    'eine': 1,
    'einer': 1,
    'einem': 1,
    'einen': 1,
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
    'fünfzehn': 15,
    'zwanzig': 20,
    'dreißig': 30,
    'anderthalb': 1.5,
    'eineinhalb': 1.5,
    'zweieinhalb': 2.5,
  };

  static const String _number = r'\d+(?:[.,]\d+)?';
  static final String _wordNumber = _wordNumbers.keys.join('|');
  static final String _amount =
      '(?:($_number)(?:\\s*(?:-|–|bis)\\s*$_number)?|($_wordNumber))';
  static const String _hours = r'(?:stunden|stunde|std\.?|h)';
  static const String _minutes = r'(?:minuten|minute|min\.?)';
  static const String _seconds = r'(?:sekunden|sekunde|sek\.?)';

  static final RegExp _timePattern = RegExp(
    '(?<![\\wäöüß])$_amount\\s*($_hours|$_minutes|$_seconds)(?![\\wäöüß])'
    // Direkt folgende Minuten gehören dazu: „1 Std. 30 Min.“
    '(?:\\s*(?:und\\s+)?($_number)\\s*$_minutes(?![\\wäöüß]))?',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _halfHour = RegExp(
    r'(?<![\wäöüß])(?:eine[rn]?\s+)?halbe[n]?\s+stunde(?![\wäöüß])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _quarterHour = RegExp(
    r'(?<![\wäöüß])viertelstunde(?![\wäöüß])',
    caseSensitive: false,
    unicode: true,
  );

  /// Zeitangaben in [text], ohne doppelte Dauern, in Lesereihenfolge.
  /// Bei Spannen („10–12 Minuten“) gilt die kürzere Zeit, damit zuerst
  /// nachgesehen wird.
  static List<DetectedTimer> timers(String text) {
    final found = <DetectedTimer>[];
    for (final match in _timePattern.allMatches(text)) {
      final value = match.group(1) != null
          ? Quantities.parseNumber(match.group(1)!)
          : _wordNumbers[match.group(2)!.toLowerCase()];
      if (value == null || value <= 0) continue;
      final unit = match.group(3)!.toLowerCase();
      var seconds = unit.startsWith('sek')
          ? value
          : unit.startsWith('min')
          ? value * 60
          : value * 3600;
      final extraMinutes = match.group(4);
      if (extraMinutes != null && !unit.startsWith('m')) {
        seconds += (Quantities.parseNumber(extraMinutes) ?? 0) * 60;
      }
      // Unsinnig lange Zeiten (z. B. „99999999 Stunden“) sind kein Timer.
      if (!seconds.isFinite || seconds > maxTimerSeconds) continue;
      found.add(
        DetectedTimer(
          duration: Duration(seconds: seconds.round()),
          start: match.start,
          end: match.end,
        ),
      );
    }
    for (final match in _halfHour.allMatches(text)) {
      found.add(
        DetectedTimer(
          duration: const Duration(minutes: 30),
          start: match.start,
          end: match.end,
        ),
      );
    }
    for (final match in _quarterHour.allMatches(text)) {
      found.add(
        DetectedTimer(
          duration: const Duration(minutes: 15),
          start: match.start,
          end: match.end,
        ),
      );
    }
    found.sort((a, b) => a.start.compareTo(b.start));
    final seen = <Duration>{};
    return [
      for (final timer in found)
        if (timer.duration.inSeconds > 0 && seen.add(timer.duration)) timer,
    ];
  }

  /// „10:00“, „0:45“ oder „1:30:00“.
  static String formatDuration(Duration duration) {
    final total = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = total ~/ 3600;
    final minutes = (total % 3600) ~/ 60;
    final seconds = total % 60;
    String two(int value) => value.toString().padLeft(2, '0');
    if (hours > 0) return '$hours:${two(minutes)}:${two(seconds)}';
    return '${two(minutes)}:${two(seconds)}';
  }

  /// Gesprochene Dauer für VoiceOver, z. B. „10 Minuten“.
  static String spokenDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    final seconds = duration.inSeconds % 60;
    final parts = [
      if (hours > 0) '$hours ${hours == 1 ? 'Stunde' : 'Stunden'}',
      if (minutes > 0) '$minutes ${minutes == 1 ? 'Minute' : 'Minuten'}',
      if (seconds > 0 || duration.inSeconds == 0)
        '$seconds ${seconds == 1 ? 'Sekunde' : 'Sekunden'}',
    ];
    return parts.join(' ');
  }

  static final RegExp _quantityPattern = RegExp(
    '(?<![\\wäöüß])$_number(?:\\s*(?:-|–|bis)\\s*$_number)?'
    r'(?:\s*(?:kg|g|ml|l|el|tl|prisen?|msp\.?|stück|zehen?|°c|°|grad|'
    r'stunden|stunde|std\.?|h|minuten|minute|min\.?|sekunden|sek\.?|cm))?'
    r'(?![\wäöüß])',
    caseSensitive: false,
    unicode: true,
  );

  /// Bereiche mit Mengen, Temperaturen und Zeitangaben, die im Kochmodus
  /// hervorgehoben werden.
  static List<TextRange> emphasis(String text) {
    final ranges = <TextRange>[
      for (final match in _quantityPattern.allMatches(text))
        TextRange(match.start, match.end),
      for (final timer in timers(text))
        if (_wordNumberAt(text, timer.start)) TextRange(timer.start, timer.end),
    ]..sort((a, b) => a.start.compareTo(b.start));
    final merged = <TextRange>[];
    for (final range in ranges) {
      if (merged.isNotEmpty && range.start <= merged.last.end) {
        final last = merged.removeLast();
        merged.add(
          TextRange(last.start, range.end > last.end ? range.end : last.end),
        );
      } else {
        merged.add(range);
      }
    }
    return merged;
  }

  static bool _wordNumberAt(String text, int start) =>
      start < text.length && !RegExp(r'\d').hasMatch(text[start]);

  /// Zutaten aus [ingredientLines], die in [step] genannt werden – in der
  /// Reihenfolge der Zutatenliste.
  static List<String> mentionedIngredients(
    String step,
    List<String> ingredientLines,
  ) {
    final words = RegExp(r'[A-Za-zÄÖÜäöüß-]+')
        .allMatches(step)
        .map((match) => IngredientNames.key(match.group(0)!))
        .where((key) => key.isNotEmpty)
        .toSet();
    final result = <String>[];
    for (final line in ingredientLines) {
      final name = Quantities.parseLine(line).name;
      final key = IngredientNames.key(name);
      if (key.isEmpty) continue;
      final head = key.split(' ').last;
      if (words.contains(key) || words.contains(head)) {
        result.add(line);
      }
    }
    return result;
  }
}
