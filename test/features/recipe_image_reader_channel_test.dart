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

  test('Foto und Scan verfügbar, wenn iOS beides meldet', () async {
    answer((_) async => 'available');
    expect(await reader.availableSources(), {
      RecipeImageSource.photoLibrary,
      RecipeImageSource.documentScan,
    });
    expect(calls.map((call) => call.method), [
      'availability',
      'scanAvailability',
    ]);
  });

  test('ohne geeignete Kamera nur Foto', () async {
    answer(
      (call) async =>
          call.method == 'availability' ? 'available' : 'unsupported',
    );
    expect(await reader.availableSources(), {RecipeImageSource.photoLibrary});
  });

  test('ohne Texterkennung auch kein Scan', () async {
    answer((_) async => 'unavailable');
    expect(await reader.availableSources(), isEmpty);
    expect(calls.single.method, 'availability');
  });

  test('ohne Kanal (z. B. Android) nicht verfügbar, ohne Absturz', () async {
    expect(await reader.availableSources(), isEmpty);
  });

  test('Fehler beim Prüfen gilt als nicht verfügbar', () async {
    answer((_) async => throw PlatformException(code: 'broken'));
    expect(await reader.availableSources(), isEmpty);
  });

  test('Scan liefert die Seiten in Reihenfolge', () async {
    answer(
      (_) async => {
        'paths': ['/tmp/seite-1.jpg', '/tmp/seite-2.jpg', 3],
        'pageCount': 2,
      },
    );
    final picked = await reader.pickImages(RecipeImageSource.documentScan);
    expect(calls.single.method, 'scanDocument');
    expect(picked.paths, ['/tmp/seite-1.jpg', '/tmp/seite-2.jpg']);
    expect(picked.omittedPages, 0);
  });

  test('Abbruch des Scans liefert nichts, ohne Fehler', () async {
    answer((_) async => null);
    final picked = await reader.pickImages(RecipeImageSource.documentScan);
    expect(picked.isEmpty, isTrue);
  });

  test('Seiten über der Höchstzahl werden gemeldet und gelöscht', () async {
    final directory = Directory.systemTemp.createTempSync('foodlog_scan_');
    addTearDown(() => directory.deleteSync(recursive: true));
    final files = [
      for (var page = 1; page <= RecipeImageReader.maxScanPages + 1; page++)
        File('${directory.path}/seite-$page.jpg')..writeAsBytesSync([page]),
    ];
    answer(
      (_) async => {
        'paths': [for (final file in files) file.path],
        'pageCount': 9,
      },
    );
    final picked = await reader.pickImages(RecipeImageSource.documentScan);
    expect(picked.paths, hasLength(RecipeImageReader.maxScanPages));
    expect(picked.paths.first, files.first.path);
    expect(picked.omittedPages, 9 - RecipeImageReader.maxScanPages);
    expect(files.last.existsSync(), isFalse);
    expect(files.first.existsSync(), isTrue);
  });

  test('verweigerte Kamera kommt als CameraAccessDeniedException', () async {
    answer((_) async => throw PlatformException(code: 'camera_denied'));
    expect(
      () => reader.pickImages(RecipeImageSource.documentScan),
      throwsA(isA<CameraAccessDeniedException>()),
    );
  });

  test('andere Fehler des Scans werden weitergegeben', () async {
    answer((_) async => throw PlatformException(code: 'scan_failed'));
    expect(
      () => reader.pickImages(RecipeImageSource.documentScan),
      throwsA(
        isA<PlatformException>().having(
          (error) => error.code,
          'code',
          'scan_failed',
        ),
      ),
    );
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
