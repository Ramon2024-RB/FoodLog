import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/features/cooking/cooking_timers.dart';

import '../support/app_harness.dart';

void main() {
  late DateTime now;
  late FakeTimerAlerts alerts;
  late CookingTimers timers;

  setUp(() {
    now = DateTime(2026, 12, 10, 18);
    alerts = FakeTimerAlerts();
    timers = CookingTimers(
      alerts: alerts,
      recipeTitle: 'Gemüsecurry',
      clock: () => now,
    );
  });

  tearDown(() => timers.dispose());

  test('Erlaubnis wird nur beim ersten Timer erfragt', () async {
    await timers.start(1, const Duration(minutes: 10));
    await timers.start(2, const Duration(minutes: 5));
    expect(alerts.prepareCalls, 1);
    expect(alerts.scheduled, hasLength(2));
  });

  test('Pause hält die Restzeit an, Weiter plant neu', () async {
    final timer = await timers.start(3, const Duration(minutes: 10));
    now = now.add(const Duration(minutes: 2, seconds: 18));
    expect(timers.label(timer), 'Schritt 3 · 07:42');

    await timers.toggle(timer);
    expect(timer.running, isFalse);
    expect(alerts.cancelled, [timer.id]);
    now = now.add(const Duration(minutes: 30));
    expect(timers.remaining(timer), const Duration(minutes: 7, seconds: 42));

    await timers.toggle(timer);
    expect(timer.running, isTrue);
    expect(alerts.scheduled, [timer.id, timer.id]);
  });

  test('Abgelaufene Timer melden sich einmal', () async {
    final finished = <int>[];
    timers.onFinished = (timer) => finished.add(timer.step);
    final timer = await timers.start(4, const Duration(seconds: 30));
    now = now.add(const Duration(seconds: 31));
    timers.tick();
    timers.tick();
    expect(finished, [4]);
    expect(timer.finished, isTrue);
    expect(timers.label(timer), 'Schritt 4 · Zeit um');

    await timers.cancel(timer);
    expect(timers.timers, isEmpty);
  });
}
