import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/features/recipes/import/recipe_image_reader.dart';

const MethodChannel _channel = MethodChannel('foodlog/text_recognition');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<MethodCall> calls;
  final reader = PlatformRecipeImageReader();

  void answer(Future<Object?> Function(MethodCall call) handler) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) {
          calls.add(call);
          return handler(call);
        });
  }

  setUp(() => calls = []);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  test('verfügbar, wenn iOS „available“ meldet', () async {
    answer((_) async => 'available');
    expect(await reader.isAvailable(), isTrue);
    expect(calls.single.method, 'availability');
  });

  test('ohne Kanal (z. B. Android) nicht verfügbar, ohne Absturz', () async {
    expect(await reader.isAvailable(), isFalse);
  });

  test('Fehler beim Prüfen gilt als nicht verfügbar', () async {
    answer((_) async => throw PlatformException(code: 'broken'));
    expect(await reader.isAvailable(), isFalse);
  });

  test('erkannte Zeilen werden mit Lage übernommen', () async {
    answer(
      (_) async => [
        {'text': 'Zutaten', 'x': 0.1, 'y': 0.2, 'width': 0.3, 'height': 0.04},
        {'text': '200 g Mehl', 'x': 0.1, 'y': 0.25, 'width': 0.3},
        'ungültig',
      ],
    );
    final lines = await reader.recognizeText('/tmp/bild.jpg');
    expect(calls.single.method, 'recognize');
    expect(calls.single.arguments, {'path': '/tmp/bild.jpg'});
    expect(lines.map((line) => line.text), ['Zutaten', '200 g Mehl']);
    expect(lines.first.top, 0.2);
    expect(lines.last.height, 0);
  });

  test('Fehler der Erkennung kommen als TextRecognitionException', () async {
    answer((_) async => throw PlatformException(code: 'unreadable_image'));
    expect(
      () => reader.recognizeText('/tmp/bild.jpg'),
      throwsA(
        isA<TextRecognitionException>().having(
          (error) => error.code,
          'code',
          'unreadable_image',
        ),
      ),
    );
  });

  test('temporäre Bilder werden gelöscht, fehlende sind kein Fehler', () async {
    final directory = Directory.systemTemp.createTempSync('foodlog_import_');
    addTearDown(() => directory.deleteSync(recursive: true));
    final image = File('${directory.path}/bild.jpg')..writeAsBytesSync([1]);
    await reader.discardImages([image.path, '${directory.path}/fehlt.jpg']);
    expect(image.existsSync(), isFalse);
  });
}
