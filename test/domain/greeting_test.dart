import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/domain/greeting.dart';

DateTime _at(int hour, int minute) => DateTime(2026, 12, 10, hour, minute);

void main() {
  test('Morgen von 05:00 bis 10:59', () {
    expect(Greeting.forTime(_at(5, 0)), 'Guten Morgen');
    expect(Greeting.forTime(_at(8, 30)), 'Guten Morgen');
    expect(Greeting.forTime(_at(10, 59)), 'Guten Morgen');
  });

  test('Tag von 11:00 bis 16:59', () {
    expect(Greeting.forTime(_at(11, 0)), 'Guten Tag');
    expect(Greeting.forTime(_at(14, 0)), 'Guten Tag');
    expect(Greeting.forTime(_at(16, 59)), 'Guten Tag');
  });

  test('Abend von 17:00 bis 04:59', () {
    expect(Greeting.forTime(_at(17, 0)), 'Guten Abend');
    expect(Greeting.forTime(_at(23, 59)), 'Guten Abend');
    expect(Greeting.forTime(_at(0, 0)), 'Guten Abend');
    expect(Greeting.forTime(_at(4, 59)), 'Guten Abend');
  });
}
