import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/cooking_steps.dart';
import 'timer_alerts.dart';

/// Ein laufender oder pausierter Kochtimer.
class CookingTimer {
  CookingTimer._({
    required this.id,
    required this.step,
    required this.duration,
    required DateTime now,
  }) : _remaining = duration,
       _endsAt = now.add(duration);

  /// Kennung, auch für die lokale Mitteilung.
  final int id;

  /// Schritt (ab 1), aus dem der Timer stammt.
  final int step;
  final Duration duration;

  Duration _remaining;
  DateTime? _endsAt;
  bool _finished = false;

  bool get running => _endsAt != null && !_finished;
  bool get finished => _finished;

  /// Verbleibende Zeit zum Zeitpunkt [now].
  Duration remainingAt(DateTime now) {
    if (_finished) return Duration.zero;
    final endsAt = _endsAt;
    if (endsAt == null) return _remaining;
    final left = endsAt.difference(now);
    return left.isNegative ? Duration.zero : left;
  }
}

/// Verwaltet mehrere parallele Kochtimer. Die Restzeit wird aus dem
/// Endzeitpunkt berechnet, damit sie auch nach dem Sperren des Bildschirms
/// stimmt. Abgelaufene Timer melden sich über [onFinished]; zusätzlich wird
/// je Timer eine lokale Mitteilung geplant, falls erlaubt.
class CookingTimers extends ChangeNotifier {
  CookingTimers({
    required this.alerts,
    required this.recipeTitle,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final TimerAlerts alerts;
  final String recipeTitle;
  final DateTime Function() _clock;

  /// Wird aufgerufen, sobald ein Timer abläuft.
  ValueChanged<CookingTimer>? onFinished;

  final List<CookingTimer> _timers = [];
  Timer? _ticker;
  bool _alertsAllowed = false;
  bool _permissionChecked = false;
  bool _disposed = false;
  static int _nextId = 1;

  List<CookingTimer> get timers => List.unmodifiable(_timers);

  /// `true`, solange ein Timer läuft oder pausiert ist.
  bool get hasActiveTimers => _timers.any((timer) => !timer.finished);

  /// `false`, wenn Mitteilungen beim ersten Timer abgelehnt wurden oder aus
  /// sind; dann gibt es bei gesperrtem Bildschirm keinen Alarm.
  bool get alertsAllowed => !_permissionChecked || _alertsAllowed;

  DateTime get now => _clock();

  Duration remaining(CookingTimer timer) => timer.remainingAt(now);

  /// Startet einen Timer für [step]. Beim ersten Timer wird nach der
  /// Erlaubnis für Mitteilungen gefragt; ohne Erlaubnis läuft er nur in der
  /// App.
  Future<CookingTimer> start(int step, Duration duration) async {
    final timer = CookingTimer._(
      id: _nextId++,
      step: step,
      duration: duration,
      now: now,
    );
    _timers.add(timer);
    _ensureTicker();
    notifyListeners();
    if (!_permissionChecked) {
      _permissionChecked = true;
      _alertsAllowed = await alerts.prepare();
    }
    await _schedule(timer);
    return timer;
  }

  /// Pause bzw. Weiter.
  Future<void> toggle(CookingTimer timer) async {
    if (timer.finished) return;
    if (timer.running) {
      timer._remaining = timer.remainingAt(now);
      timer._endsAt = null;
      if (!_disposed) notifyListeners();
      await alerts.cancel(timer.id);
    } else {
      timer._endsAt = now.add(timer._remaining);
      _ensureTicker();
      if (!_disposed) notifyListeners();
      await _schedule(timer);
    }
  }

  /// Bricht einen Timer ab bzw. entfernt einen abgelaufenen.
  Future<void> cancel(CookingTimer timer) async {
    _timers.remove(timer);
    if (!_disposed) notifyListeners();
    await alerts.cancel(timer.id);
  }

  /// Prüft alle Timer, z. B. nach der Rückkehr in die App.
  void tick() {
    final current = now;
    var changed = false;
    for (final timer in _timers) {
      if (timer.running && timer.remainingAt(current) == Duration.zero) {
        timer._finished = true;
        timer._endsAt = null;
        onFinished?.call(timer);
      }
      changed = true;
    }
    if (!_timers.any((timer) => timer.running)) {
      _ticker?.cancel();
      _ticker = null;
    }
    if (changed) notifyListeners();
  }

  void _ensureTicker() {
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  Future<void> _schedule(CookingTimer timer) async {
    final endsAt = timer._endsAt;
    if (_disposed || !_alertsAllowed || endsAt == null || timer.finished) {
      return;
    }
    await alerts.schedule(
      id: timer.id,
      title: 'Timer abgelaufen',
      body: '$recipeTitle · Schritt ${timer.step}',
      at: endsAt,
    );
  }

  /// Beendet alle Timer und entfernt geplante Mitteilungen.
  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    for (final timer in _timers) {
      alerts.cancel(timer.id);
    }
    _timers.clear();
    super.dispose();
  }

  /// Text für die Pille: „Schritt 3 · 07:42“ bzw. „Zeit um“.
  String label(CookingTimer timer) => timer.finished
      ? 'Schritt ${timer.step} · Zeit um'
      : 'Schritt ${timer.step} · '
            '${CookingSteps.formatDuration(remaining(timer))}';
}
