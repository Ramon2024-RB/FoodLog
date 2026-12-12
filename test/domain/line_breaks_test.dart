import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/domain/line_breaks.dart';

void main() {
  group('LineBreaks.joinHyphenated', () {
    String? join(
      String a,
      String b, {
      bool english = true,
      String context = '',
    }) => LineBreaks.joinHyphenated(a, b, english: english, context: context);

    test('Silbentrennung wird aufgelöst', () {
      expect(join('under a pre-', 'heated grill'), 'under a preheated grill');
      expect(join('each slice gen-', 'erously'), 'each slice generously');
      expect(join('Zwie-', 'beln würfeln', english: false), 'Zwiebeln würfeln');
    });

    test('echte Bindestriche bleiben erhalten', () {
      expect(join('the sun-', 'dried tomatoes'), 'the sun-dried tomatoes');
      expect(join('2 just-', 'ripe avocados'), '2 just-ripe avocados');
      expect(join('a plant-', 'based spread'), 'a plant-based spread');
      expect(join('Vanille-', 'Zucker', english: false), 'Vanille-Zucker');
    });

    test('Schreibweise im übrigen Text entscheidet', () {
      expect(
        join('the pre-', 'heated pan', context: 'Use a pre-heated pan.'),
        'the pre-heated pan',
      );
      expect(
        join('the sun-', 'dried tomatoes', context: 'sundried tomatoes'),
        'the sundried tomatoes',
      );
    });

    test('vor „und“/„or“ und ohne Bindestrich wird nichts verbunden', () {
      expect(join('Obst-', 'und Gemüse', english: false), isNull);
      expect(join('pre-', 'or post-baking'), isNull);
      expect(join('salt and', 'pepper'), isNull);
      expect(join('pre-', '200 g'), isNull);
    });
  });

  test('LineBreaks.join setzt sonst ein Leerzeichen', () {
    expect(
      LineBreaks.join('salt and freshly ground black', 'pepper', english: true),
      'salt and freshly ground black pepper',
    );
    expect(
      LineBreaks.join('2 avocados, halved and', 'stoned', english: true),
      '2 avocados, halved and stoned',
    );
  });
}
