/// Setzt den Text einer Spracheingabe aus mehreren Abschnitten zusammen.
///
/// Die Erkennung auf dem Gerät beendet nach einer Sprechpause ihren Abschnitt
/// (dann startet `ios/Runner/SpeechInputChannel.swift` sofort einen neuen)
/// oder beginnt ihren Teiltext von vorn. Beides darf nichts verlieren: Fertige
/// Abschnitte bleiben fest, neue Teiltexte werden angehängt. Abschnitte werden
/// mit „, “ verbunden, damit `ShoppingInput.split` sie als eigene Artikel
/// trennt.
library;

class SpeechTranscript {
  final List<String> _segments = [];
  String _current = '';

  /// Die Erkennung hat eine Sprechpause gemeldet; ein danach kürzerer oder
  /// anders beginnender Teiltext ist ein neuer Abschnitt.
  bool _afterPause = false;

  /// Der gesamte bisher erkannte Text: feste Abschnitte und aktueller
  /// Teiltext.
  String get text => join([..._segments, _current]);

  /// Übernimmt ein Ergebnis der Erkennung. [pause]: Die Erkennung hat das
  /// Ende einer Äußerung gemeldet. [segmentEnd]: Der Abschnitt ist
  /// abgeschlossen, weitere Teiltexte gehören zu einem neuen Abschnitt.
  void add(String text, {bool pause = false, bool segmentEnd = false}) {
    final trimmed = text.trim();
    if (trimmed.isNotEmpty) {
      if (_startsOver(trimmed)) _commit();
      _current = trimmed;
    }
    if (segmentEnd) {
      _commit();
    } else if (trimmed.isNotEmpty || pause) {
      _afterPause = pause;
    }
  }

  void _commit() {
    if (_current.isNotEmpty) _segments.add(_current);
    _current = '';
    _afterPause = false;
  }

  // Erkennt, dass die Erkennung ihren Teiltext neu begonnen hat. Übliche
  // Korrekturen („Milch zwei“ → „Milch, 2“, „zwei Liter“ → „2 l“) behalten
  // die Zahl der Wörter oder den Anfang. Ohne Pausenmeldung gilt als
  // Neubeginn: weniger Wörter und ein anderer Anfang, oder mindestens zwei
  // Wörter weniger und Abweichung vor dem Ende.
  bool _startsOver(String next) {
    if (_current.isEmpty) return false;
    final before = _words(_current);
    final after = _words(next);
    if (before.isEmpty || after.isEmpty) return false;
    var shared = 0;
    while (shared < before.length &&
        shared < after.length &&
        before[shared] == after[shared]) {
      shared++;
    }
    if (shared == before.length) return false;
    if (_afterPause) return shared == 0 || after.length < before.length;
    return (shared == 0 || after.length + 1 < before.length) &&
        after.length < before.length &&
        shared < after.length;
  }

  // Wörter ohne Satzzeichen und Großschreibung für den Vergleich.
  static List<String> _words(String text) => [
    for (final word in text.toLowerCase().split(RegExp(r'\s+')))
      if (word.replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '')
          case final cleaned when cleaned.isNotEmpty)
        cleaned,
  ];

  static final RegExp _leadingSeparators = RegExp(r'^[\s,;]+');
  static final RegExp _trailingSeparators = RegExp(r'[\s,;.!?]+$');

  /// Verbindet Abschnitte mit „, “ ohne doppelte Kommas oder Satzzeichen an
  /// den Grenzen.
  static String join(Iterable<String> parts) => [
    for (final part in parts)
      if (part
              .replaceFirst(_leadingSeparators, '')
              .replaceFirst(_trailingSeparators, '')
          case final cleaned when cleaned.isNotEmpty)
        cleaned,
  ].join(', ');
}
