import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Grund, aus dem eine Übersetzung nicht zustande kam.
enum TranslationFailure {
  /// Das Gerät kann Englisch–Deutsch nicht übersetzen (Sprachpaar auf
  /// diesem Gerät nicht unterstützt).
  unsupported,

  /// Abgebrochen, oder das Laden des Sprachpakets wurde abgelehnt.
  cancelled,

  /// Sonstiger Fehler der Übersetzung.
  failed,
}

/// Die Übersetzung ist gescheitert oder wurde abgebrochen.
class RecipeTranslationException implements Exception {
  const RecipeTranslationException(this.failure);

  final TranslationFailure failure;

  @override
  String toString() => 'RecipeTranslationException(${failure.name})';
}

/// Übersetzt englische Rezepttexte ins Deutsche – ausschließlich auf dem
/// Gerät.
abstract interface class RecipeTranslator {
  /// `true`, wenn Englisch–Deutsch auf dem Gerät übersetzt werden kann.
  /// Dazu zählt ein noch nicht geladenes Sprachpaket: Das System bietet
  /// beim ersten Übersetzen selbst das Laden an.
  Future<bool> isAvailable();

  /// Übersetzt [texts] und liefert die Ergebnisse in derselben Reihenfolge.
  /// Wirft [RecipeTranslationException].
  Future<List<String>> translate(List<String> texts);

  /// Bricht eine laufende Übersetzung ab; [translate] endet dann mit
  /// [TranslationFailure.cancelled].
  Future<void> cancel();
}

/// Übersetzung über den Kanal `foodlog/translation` (siehe
/// `ios/Runner/TranslationChannel.swift`, Apples Translation-Framework). Ohne Kanal (z. B. Android) gibt es keine Übersetzung.
class PlatformRecipeTranslator implements RecipeTranslator {
  static const MethodChannel _channel = MethodChannel('foodlog/translation');

  @override
  Future<bool> isAvailable() async {
    try {
      final status = await _channel.invokeMethod<String>('availability');
      return status == 'installed' || status == 'supported';
    } on MissingPluginException {
      return false;
    } on PlatformException catch (error) {
      debugPrint('FoodLog: Übersetzung nicht prüfbar – $error');
      return false;
    }
  }

  @override
  Future<List<String>> translate(List<String> texts) async {
    if (texts.isEmpty) return const [];
    final List<String>? result;
    try {
      result = await _channel.invokeListMethod<String>('translate', {
        'texts': texts,
      });
    } on MissingPluginException {
      throw const RecipeTranslationException(TranslationFailure.unsupported);
    } on PlatformException catch (error) {
      throw RecipeTranslationException(switch (error.code) {
        'unsupported' => TranslationFailure.unsupported,
        'cancelled' => TranslationFailure.cancelled,
        _ => TranslationFailure.failed,
      });
    }
    if (result == null || result.length != texts.length) {
      throw const RecipeTranslationException(TranslationFailure.failed);
    }
    return result;
  }

  @override
  Future<void> cancel() async {
    try {
      await _channel.invokeMethod<void>('cancel');
    } on MissingPluginException {
      return;
    } on PlatformException catch (error) {
      debugPrint('FoodLog: Übersetzung nicht abgebrochen – $error');
    }
  }
}
