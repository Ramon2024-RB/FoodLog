import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/domain/cooking_steps.dart';

List<String> _labels(String text) => [
  for (final timer in CookingSteps.timers(text)) timer.label,
];

void main() {
  group('Timer-Erkennung', () {
    test('erkennt Minuten, Stunden und Sekunden', () {
      expect(_labels('Nudeln 10 Minuten kochen.'), ['10:00']);
      expect(_labels('Im Ofen 1 Std. backen.'), ['1:00:00']);
      expect(_labels('2 h ziehen lassen, dann 30 Sekunden rühren.'), [
        '2:00:00',
        '00:30',
      ]);
      expect(_labels('5 Min. ruhen lassen'), ['05:00']);
      expect(_labels('1,5 Stunden schmoren'), ['1:30:00']);
    });

    test('riesige Zeitangaben stürzen nicht ab und sind kein Timer', () {
      expect(_labels('${'9' * 400} Minuten warten'), isEmpty);
      expect(_labels('99999999 Stunden ruhen lassen'), isEmpty);
      expect(_labels('12 Stunden ruhen lassen'), ['12:00:00']);
    });

    test('verbindet Stunden mit folgenden Minuten', () {
      expect(_labels('1 Std. 30 Min. garen'), ['1:30:00']);
      expect(_labels('2 Stunden und 15 Minuten backen'), ['2:15:00']);
    });

    test('nimmt bei Spannen die kürzere Zeit', () {
      expect(_labels('20–25 Minuten backen'), ['20:00']);
      expect(_labels('8 bis 10 Minuten garen'), ['08:00']);
    });

    test('versteht Zahlwörter, halbe Stunde und Viertelstunde', () {
      expect(_labels('zehn Minuten quellen lassen'), ['10:00']);
      expect(_labels('eineinhalb Stunden ruhen lassen'), ['1:30:00']);
      expect(_labels('eine halbe Stunde kühlen'), ['30:00']);
      expect(_labels('eine Viertelstunde ziehen lassen'), ['15:00']);
    });

    test('meldet gleiche Dauern nur einmal und ignoriert Mengen', () {
      expect(_labels('10 Minuten kochen, dann noch 10 Minuten ruhen'), [
        '10:00',
      ]);
      expect(_labels('250 g Mehl und 2 EL Zucker verrühren'), isEmpty);
      expect(_labels('Ofen auf 180 °C vorheizen'), isEmpty);
      expect(_labels('Minutensteaks anbraten'), isEmpty);
    });

    test('liefert die Position im Text', () {
      const text = 'Danach 15 Minuten backen.';
      final timer = CookingSteps.timers(text).single;
      expect(text.substring(timer.start, timer.end), '15 Minuten');
    });
  });

  test('formatiert Dauern für Anzeige und VoiceOver', () {
    expect(CookingSteps.formatDuration(const Duration(minutes: 7)), '07:00');
    expect(
      CookingSteps.formatDuration(const Duration(hours: 1, seconds: 5)),
      '1:00:05',
    );
    expect(
      CookingSteps.spokenDuration(const Duration(minutes: 10)),
      '10 Minuten',
    );
  });

  test('hebt Mengen und Zeiten hervor', () {
    const text = '200 g Reis 10 Minuten kochen';
    final ranges = CookingSteps.emphasis(text);
    expect(
      [for (final range in ranges) text.substring(range.start, range.end)],
      ['200 g', '10 Minuten'],
    );
  });

  test('findet im Schritt genannte Zutaten', () {
    expect(
      CookingSteps.mentionedIngredients('Die Zwiebeln in Butter anbraten.', [
        '250 g Mehl',
        '2 Zwiebeln',
        '30 g Butter',
      ]),
      ['2 Zwiebeln', '30 g Butter'],
    );
  });
}
