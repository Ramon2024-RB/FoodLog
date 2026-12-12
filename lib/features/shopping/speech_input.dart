import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/speech_transcript.dart';

/// Ob die Spracheingabe angeboten wird.
enum SpeechAvailability {
  /// Erkennung auf dem Gerät für Deutsch ist möglich.
  available,

  /// Vor der ersten Erlaubnis lässt sich das nicht sicher feststellen; der
  /// Knopf wird gezeigt und nach dem Erlauben erneut geprüft.
  unknown,

  /// Keine Erkennung auf dem Gerät: Der Knopf bleibt ausgeblendet.
  unavailable,
}

/// Ergebnis der Erlaubnisabfrage für Mikrofon und Spracherkennung.
enum SpeechPermission { granted, denied, unavailable }

/// Spracheingabe für die Einkaufsliste. Die Sprache wird ausschließlich auf
/// dem Gerät erkannt; ohne Erkennung auf dem Gerät gibt es keine
/// Spracheingabe.
abstract interface class SpeechInput {
  Future<SpeechAvailability> availability();

  /// Fragt beim ersten Tippen nach Mikrofon und Spracherkennung.
  Future<SpeechPermission> requestPermission();

  /// Startet die Aufnahme. [onText] erhält jeweils den gesamten bisher
  /// erkannten Text. Sprechpausen beenden die Aufnahme nicht; [onEnd] wird
  /// erst nach [stop] (oder bei einem Fehler) genau einmal aufgerufen;
  /// `failed` ist dann `true`, wenn die Erkennung abbrach.
  Future<void> start({
    required ValueChanged<String> onText,
    required ValueChanged<bool> onEnd,
  });

  /// Beendet die Aufnahme; der letzte Text folgt über `onEnd`.
  Future<void> stop();

  /// Bricht die Aufnahme ohne weitere Rückmeldung ab.
  Future<void> cancel();

  /// Öffnet die Einstellungen der App im System.
  Future<void> openSystemSettings();
}

/// Spracheingabe über `SFSpeechRecognizer` mit
/// `requiresOnDeviceRecognition` (siehe `ios/Runner/SpeechInputChannel.swift`).
class PlatformSpeechInput implements SpeechInput {
  static const MethodChannel _channel = MethodChannel('foodlog/speech');
  static const MethodChannel _system = MethodChannel('foodlog/system');

  ValueChanged<String>? _onText;
  ValueChanged<bool>? _onEnd;
  SpeechTranscript _transcript = SpeechTranscript();

  @override
  Future<SpeechAvailability> availability() async {
    try {
      final value = await _channel.invokeMethod<String>('availability');
      return switch (value) {
        'available' => SpeechAvailability.available,
        'unknown' => SpeechAvailability.unknown,
        _ => SpeechAvailability.unavailable,
      };
    } on MissingPluginException {
      // Andere Plattformen als iOS bieten keine Spracheingabe.
      return SpeechAvailability.unavailable;
    } on PlatformException catch (error) {
      debugPrint('FoodLog: Spracheingabe nicht prüfbar – $error');
      return SpeechAvailability.unavailable;
    }
  }

  @override
  Future<SpeechPermission> requestPermission() async {
    final value = await _channel.invokeMethod<String>('requestPermission');
    return switch (value) {
      'granted' => SpeechPermission.granted,
      'denied' => SpeechPermission.denied,
      _ => SpeechPermission.unavailable,
    };
  }

  @override
  Future<void> start({
    required ValueChanged<String> onText,
    required ValueChanged<bool> onEnd,
  }) async {
    _onText = onText;
    _onEnd = onEnd;
    _transcript = SpeechTranscript();
    _channel.setMethodCallHandler(_handle);
    await _channel.invokeMethod<void>('start');
  }

  Future<void> _handle(MethodCall call) async {
    switch (call.method) {
      // Teiltext des laufenden Abschnitts. `pause`: Die Erkennung meldet das
      // Ende einer Äußerung; `segmentEnd`: Der Abschnitt ist fertig, die
      // Aufnahme läuft mit einem neuen weiter.
      case 'onText':
        final onText = _onText;
        if (onText == null) return;
        final arguments = call.arguments as Map<Object?, Object?>;
        _transcript.add(
          arguments['text'] as String? ?? '',
          pause: arguments['pause'] == true,
          segmentEnd: arguments['segmentEnd'] == true,
        );
        onText(_transcript.text);
      case 'onEnd':
        final onEnd = _onEnd;
        _onText = null;
        _onEnd = null;
        onEnd?.call(call.arguments != null);
    }
  }

  @override
  Future<void> stop() => _channel.invokeMethod<void>('stop');

  @override
  Future<void> cancel() async {
    _onText = null;
    _onEnd = null;
    await _channel.invokeMethod<void>('cancel');
  }

  @override
  Future<void> openSystemSettings() =>
      _system.invokeMethod<void>('openSettings');
}
