import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/domain/shopping_input.dart';
import 'package:foodlog/domain/speech_transcript.dart';

List<String> _names(String text) => [
  for (final entry in ShoppingInput.parseSpoken(text)) entry.name,
];

void main() {
  test('Teiltexte eines Abschnitts ersetzen einander', () {
    final transcript = SpeechTranscript()
      ..add('Milch')
      ..add('Milch zwei')
      ..add('Milch, 2 Eier');
    expect(transcript.text, 'Milch, 2 Eier');
  });

  test('Abgeschlossene Abschnitte bleiben fest und werden mit Komma '
      'verbunden', () {
    final transcript = SpeechTranscript()
      ..add('Milch, 2 Eier.', segmentEnd: true)
      ..add('und Tomaten')
      ..add('und Tomaten,', segmentEnd: true)
      ..add('Brot');
    expect(transcript.text, 'Milch, 2 Eier, und Tomaten, Brot');
    expect(_names(transcript.text), ['Milch', 'Eier', 'Tomaten', 'Brot']);
  });

  test('Leerer Abschluss übernimmt den bisherigen Teiltext', () {
    final transcript = SpeechTranscript()
      ..add('Butter')
      ..add('', segmentEnd: true)
      ..add('Käse');
    expect(transcript.text, 'Butter, Käse');
  });

  test('Neu beginnender Teiltext nach einer Pause geht nicht verloren', () {
    final transcript = SpeechTranscript()
      ..add('2 Eier und Butter')
      ..add('2 Eier und Butter', pause: true)
      ..add('2')
      ..add('2 Tomaten');
    expect(transcript.text, '2 Eier und Butter, 2 Tomaten');
    expect(_names(transcript.text), ['Eier', 'Butter', 'Tomaten']);
  });

  test('Nach einer Pause fortgesetzter Teiltext wird nicht verdoppelt', () {
    final transcript = SpeechTranscript()
      ..add('Milch', pause: true)
      ..add('Milch und Brot');
    expect(transcript.text, 'Milch und Brot');
  });

  test('Neu beginnender Teiltext ohne Pausenmeldung wird erkannt', () {
    final transcript = SpeechTranscript()
      ..add('Milch, 2 Eier und Tomaten')
      ..add('Brot')
      ..add('Brot und Käse');
    expect(transcript.text, 'Milch, 2 Eier und Tomaten, Brot und Käse');
    expect(_names(transcript.text), [
      'Milch',
      'Eier',
      'Tomaten',
      'Brot',
      'Käse',
    ]);
  });

  test('Korrekturen am Anfang zählen nicht als Neubeginn', () {
    final transcript = SpeechTranscript()
      ..add('Mehl zwei Liter')
      ..add('Milch, 2 l');
    expect(transcript.text, 'Milch, 2 l');
  });

  test('Kurzer Neubeginn mit gleichem ersten Wort wird erkannt', () {
    final transcript = SpeechTranscript()
      ..add('2 Eier und Butter')
      ..add('2 Tomaten');
    expect(transcript.text, '2 Eier und Butter, 2 Tomaten');
  });

  test('Verbinden vermeidet doppelte Kommas', () {
    expect(
      SpeechTranscript.join(['Milch,', ', Eier;', '  ', 'Brot.']),
      'Milch, Eier, Brot',
    );
    expect(SpeechTranscript.join(['', '']), '');
  });
}
