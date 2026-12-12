import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/domain/shopping_input.dart';
import 'package:foodlog/features/shopping/speech_input.dart';

const MethodChannel _channel = MethodChannel('foodlog/speech');

/// Simuliert eine Rückmeldung der iOS-Seite über den Kanal.
Future<void> _native(String method, [Object? arguments]) async {
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        _channel.name,
        _channel.codec.encodeMethodCall(MethodCall(method, arguments)),
        (_) {},
      );
}

Future<void> _text(
  String text, {
  bool pause = false,
  bool segmentEnd = false,
}) =>
    _native('onText', {'text': text, 'pause': pause, 'segmentEnd': segmentEnd});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> calls;
  late List<String> texts;
  late List<bool> ends;
  late PlatformSpeechInput speech;

  setUp(() async {
    calls = [];
    texts = [];
    ends = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          calls.add(call.method);
          return null;
        });
    speech = PlatformSpeechInput();
    await speech.start(onText: texts.add, onEnd: ends.add);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  test('Mehrere Abschnitte ergeben zusammen die richtigen Artikel', () async {
    await _text('Milch');
    await _text('Milch, 2 Eier');
    await _text('Milch, 2 Eier.', segmentEnd: true);
    await _text('Tomaten');
    await _text('Tomaten und eine Gurke', segmentEnd: true);
    await _text('ein Pfund Hackfleisch');

    expect(
      texts.last,
      'Milch, 2 Eier, Tomaten und eine Gurke, ein Pfund Hackfleisch',
    );
    expect(ends, isEmpty);
    expect(
      [
        for (final entry in ShoppingInput.parseSpoken(texts.last))
          (entry.name, entry.quantity, entry.unit),
      ],
      [
        ('Milch', 0, 'Stück'),
        ('Eier', 2, 'Stück'),
        ('Tomaten', 0, 'Stück'),
        ('Gurke', 1, 'Stück'),
        ('Hackfleisch', 500, 'g'),
      ],
    );
  });

  test(
    'Neubeginn des Teiltexts nach einer Pause geht nicht verloren',
    () async {
      await _text('Butter und Käse');
      await _text('Butter und Käse', pause: true);
      await _text('Brot');

      expect(texts.last, 'Butter und Käse, Brot');
      expect(ends, isEmpty);
    },
  );

  test('Die Aufnahme endet erst mit der Meldung nach Stopp', () async {
    await _text('Milch', segmentEnd: true);
    await _text('Eier', segmentEnd: true);
    expect(ends, isEmpty);

    await speech.stop();
    expect(calls, ['start', 'stop']);
    await _text('', segmentEnd: true);
    await _native('onEnd');

    expect(ends, [false]);
    expect(texts.last, 'Milch, Eier');
  });

  test('Abbruch der Erkennung meldet einen Fehler', () async {
    await _text('Milch');
    await _native('onEnd', 'recognition_failed');
    expect(ends, [true]);
    // Danach eintreffende Meldungen werden ignoriert.
    await _text('Eier');
    expect(texts, ['Milch']);
  });

  test('Neuer Start beginnt mit leerem Text', () async {
    await _text('Milch', segmentEnd: true);
    await _native('onEnd');
    await speech.start(onText: texts.add, onEnd: ends.add);
    await _text('Brot');
    expect(texts.last, 'Brot');
  });
}
