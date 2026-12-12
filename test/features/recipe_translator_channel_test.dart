import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/features/recipes/import/recipe_translator.dart';

const MethodChannel _channel = MethodChannel('foodlog/translation');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<MethodCall> calls;
  final translator = PlatformRecipeTranslator();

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

  group('Verfügbarkeit', () {
    for (final (status, expected) in [
      ('installed', true),
      ('supported', true),
      ('unsupported', false),
      ('unavailable', false),
    ]) {
      test('„$status“ → $expected', () async {
        answer((_) async => status);
        expect(await translator.isAvailable(), expected);
        expect(calls.single.method, 'availability');
      });
    }

    test('ohne Kanal (z. B. Android) nicht verfügbar', () async {
      expect(await translator.isAvailable(), isFalse);
    });

    test('Fehler beim Prüfen gilt als nicht verfügbar', () async {
      answer((_) async => throw PlatformException(code: 'failed'));
      expect(await translator.isAvailable(), isFalse);
    });
  });

  test('übersetzt in derselben Reihenfolge', () async {
    answer(
      (call) async => [
        for (final text
            in (call.arguments as Map<Object?, Object?>)['texts']!
                as List<Object?>)
          'de:$text',
      ],
    );
    expect(await translator.translate(['flour', 'sugar']), [
      'de:flour',
      'de:sugar',
    ]);
    expect(calls.single.method, 'translate');
    expect(calls.single.arguments, {
      'texts': ['flour', 'sugar'],
    });
  });

  test('leerer Auftrag ruft das Gerät nicht auf', () async {
    answer((_) async => <String>[]);
    expect(await translator.translate(const []), isEmpty);
    expect(calls, isEmpty);
  });

  group('Fehler', () {
    Future<TranslationFailure> failureOf(
      Future<Object?> Function() reply,
    ) async {
      answer((_) => reply());
      try {
        await translator.translate(['flour']);
      } on RecipeTranslationException catch (error) {
        return error.failure;
      }
      fail('Keine RecipeTranslationException');
    }

    test('Fehlercodes des Geräts', () async {
      expect(
        await failureOf(
          () async => throw PlatformException(code: 'unsupported'),
        ),
        TranslationFailure.unsupported,
      );
      expect(
        await failureOf(() async => throw PlatformException(code: 'cancelled')),
        TranslationFailure.cancelled,
      );
      expect(
        await failureOf(() async => throw PlatformException(code: 'failed')),
        TranslationFailure.failed,
      );
      expect(
        await failureOf(() async => throw PlatformException(code: 'other')),
        TranslationFailure.failed,
      );
    });

    test('falsche Anzahl Ergebnisse gilt als Fehler', () async {
      expect(
        await failureOf(() async => ['eins', 'zwei']),
        TranslationFailure.failed,
      );
    });

    test('ohne Kanal nicht unterstützt', () async {
      try {
        await translator.translate(['flour']);
        fail('Keine RecipeTranslationException');
      } on RecipeTranslationException catch (error) {
        expect(error.failure, TranslationFailure.unsupported);
      }
    });
  });

  test(
    'Abbrechen wird an das Gerät gemeldet, ohne Kanal kein Fehler',
    () async {
      await translator.cancel();
      answer((_) async => null);
      await translator.cancel();
      expect(calls.single.method, 'cancel');
    },
  );
}
